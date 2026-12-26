import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { PROJECT_ROOT, dataDir } from './config.js';

const PUBLIC_DIR = path.join(PROJECT_ROOT, 'public');
const SESSION_COOKIE = 'pt_session';
const SESSION_TTL_MS = 12 * 60 * 60 * 1000;
const LOGIN_WINDOW_MS = 10 * 60 * 1000;
const LOGIN_MAX_FAILS = 6;

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.ttf': 'font/ttf',
  '.woff2': 'font/woff2',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8',
};

function sessionSecret() {
  if (process.env.SESSION_SECRET?.trim()) return process.env.SESSION_SECRET.trim();
  const dir = dataDir();
  fs.mkdirSync(dir, { recursive: true });
  const file = path.join(dir, '.secret');
  if (fs.existsSync(file)) {
    const saved = fs.readFileSync(file, 'utf8').trim();
    if (saved) return saved;
  }
  const generated = crypto.randomBytes(48).toString('hex');
  fs.writeFileSync(file, generated, { mode: 0o600 });
  return generated;
}

function hmac(secret, value) {
  return crypto.createHmac('sha256', secret).update(value).digest('hex');
}

function safeEqual(a, b) {
  const left = crypto.createHash('sha256').update(String(a)).digest();
  const right = crypto.createHash('sha256').update(String(b)).digest();
  return crypto.timingSafeEqual(left, right);
}

export function parseCookies(header = '') {
  const out = {};
  for (const part of String(header).split(';')) {
    const eq = part.indexOf('=');
    if (eq === -1) continue;
    const key = part.slice(0, eq).trim();
    if (!key) continue;
    out[key] = decodeURIComponent(part.slice(eq + 1).trim());
  }
  return out;
}

export function createSession(secret, now = Date.now()) {
  const expires = now + SESSION_TTL_MS;
  const payload = `v1.${expires}`;
  return `${payload}.${hmac(secret, payload)}`;
}

export function verifySession(token, secret, now = Date.now()) {
  if (!token) return false;
  const parts = String(token).split('.');
  if (parts.length !== 3 || parts[0] !== 'v1') return false;
  const expires = Number(parts[1]);
  if (!Number.isFinite(expires) || expires < now) return false;
  return safeEqual(parts[2], hmac(secret, `v1.${expires}`));
}

function sendJson(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'content-length': Buffer.byteLength(payload),
  });
  res.end(payload);
}

function readBody(req, limit = 64 * 1024) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (chunk) => {
      size += chunk.length;
      if (size > limit) {
        reject(new Error('بدنهٔ درخواست بیش از حد بزرگ است'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      if (!chunks.length) return resolve({});
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        reject(new Error('JSON نامعتبر است'));
      }
    });
    req.on('error', reject);
  });
}

function securityHeaders(res) {
  res.setHeader('x-content-type-options', 'nosniff');
  res.setHeader('referrer-policy', 'no-referrer');
  res.setHeader(
    'content-security-policy',
    "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; script-src 'self'; " +
      "font-src 'self'; connect-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors *",
  );
}

export function createDashboardServer({ team, store, service, logger = console, env = process.env }) {
  const secret = sessionSecret();
  const password = String(env.DASHBOARD_PASSWORD || '').trim();
  const devOpen = String(env.DEV_ALLOW_NO_PASSWORD || '') === '1' && !password;
  const loginAttempts = new Map();

  function isAuthed(req) {
    if (devOpen) return true;
    const cookies = parseCookies(req.headers.cookie || '');
    return verifySession(cookies[SESSION_COOKIE], secret);
  }

  function setSessionCookie(req, res) {
    const token = createSession(secret);
    const secure = String(req.headers['x-forwarded-proto'] || '').includes('https') ? '; Secure' : '';
    res.setHeader(
      'set-cookie',
      `${SESSION_COOKIE}=${token}; Path=/; HttpOnly; SameSite=Lax; Max-Age=${Math.floor(SESSION_TTL_MS / 1000)}${secure}`,
    );
  }

  function clearSessionCookie(res) {
    res.setHeader('set-cookie', `${SESSION_COOKIE}=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0`);
  }

  function clientIp(req) {
    return String(req.headers['x-forwarded-for'] || '').split(',')[0].trim() || req.socket.remoteAddress || 'unknown';
  }

  function rateLimited(ip) {
    const entry = loginAttempts.get(ip);
    if (!entry) return false;
    if (Date.now() > entry.resetAt) {
      loginAttempts.delete(ip);
      return false;
    }
    return entry.fails >= LOGIN_MAX_FAILS;
  }

  function noteFail(ip) {
    const now = Date.now();
    const entry = loginAttempts.get(ip);
    if (!entry || now > entry.resetAt) {
      loginAttempts.set(ip, { fails: 1, resetAt: now + LOGIN_WINDOW_MS });
      return;
    }
    entry.fails += 1;
  }

  function serveStatic(req, res, pathname) {
    let rel = pathname === '/' ? '/index.html' : pathname;
    const filePath = path.join(PUBLIC_DIR, path.normalize(rel).replace(/^(\.\.[/\\])+/, ''));
    if (!filePath.startsWith(PUBLIC_DIR)) {
      res.writeHead(403).end('forbidden');
      return;
    }
    if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' }).end('پیدا نشد');
      return;
    }
    const ext = path.extname(filePath).toLowerCase();
    const body = fs.readFileSync(filePath);
    res.writeHead(200, {
      'content-type': MIME[ext] || 'application/octet-stream',
      'content-length': body.length,
      'cache-control': ext === '.html' ? 'no-store' : 'public, max-age=3600',
    });
    res.end(body);
  }

  function requireAuth(req, res) {
    if (isAuthed(req)) return true;
    sendJson(res, 401, { ok: false, error: 'برای ادامه وارد شوید', authRequired: true });
    return false;
  }

  async function handleApi(req, res, url) {
    const route = `${req.method} ${url.pathname}`;

    if (route === 'GET /api/healthz') {
      sendJson(res, 200, { ok: true, uptime: Math.round(process.uptime()) });
      return;
    }

    if (route === 'GET /api/session') {
      sendJson(res, 200, { ok: true, authed: isAuthed(req), devOpen, passwordConfigured: Boolean(password) });
      return;
    }

    if (route === 'POST /api/login') {
      const ip = clientIp(req);
      if (rateLimited(ip)) {
        sendJson(res, 429, { ok: false, error: 'تلاش‌های ناموفق زیاد بود؛ ۱۰ دقیقه بعد دوباره امتحان کنید' });
        return;
      }
      if (!password) {
        const hint = devOpen
          ? 'حالت توسعه: ورود بدون رمز مجاز است'
          : 'رمز داشبورد تنظیم نشده است؛ DASHBOARD_PASSWORD را در .env بگذارید';
        sendJson(res, 403, { ok: false, error: hint });
        return;
      }
      const body = await readBody(req);
      if (!body?.password || !safeEqual(body.password, password)) {
        noteFail(ip);
        store.log('warn', null, `تلاش ورود ناموفق از ${ip}`);
        sendJson(res, 401, { ok: false, error: 'رمز اشتباه است' });
        return;
      }
      loginAttempts.delete(ip);
      setSessionCookie(req, res);
      store.log('info', null, `ورود موفق به داشبورد از ${ip}`);
      sendJson(res, 200, { ok: true });
      return;
    }

    if (route === 'POST /api/logout') {
      clearSessionCookie(res);
      sendJson(res, 200, { ok: true });
      return;
    }

    if (!requireAuth(req, res)) return;

    if (route === 'GET /api/state') {
      const bots = service.list();
      const health = await service.healthAll();
      const healthById = new Map(health.map((item) => [item.id, item]));
      sendJson(res, 200, {
        ok: true,
        groupChatId: service.groupChatId(),
        conductorReady: Boolean(team.conductorToken),
        adminUserIds: team.adminUserIds,
        bots: bots.map((bot) => ({ ...bot, health: healthById.get(bot.id) || bot.health })),
        logs: store.logs(50),
        generatedAt: new Date().toISOString(),
      });
      return;
    }

    if (route === 'GET /api/logs') {
      const limit = Math.min(Number(url.searchParams.get('limit') || 50) || 50, 250);
      sendJson(res, 200, { ok: true, logs: store.logs(limit) });
      return;
    }

    if (route === 'POST /api/health') {
      const health = await service.healthAll({ force: true });
      sendJson(res, 200, { ok: true, health });
      return;
    }

    if (route === 'POST /api/broadcast') {
      const body = await readBody(req);
      const text = String(body?.text || '').trim();
      if (!text) {
        sendJson(res, 400, { ok: false, error: 'متن خالی است' });
        return;
      }
      try {
        await service.broadcast(text);
        sendJson(res, 200, { ok: true });
      } catch (error) {
        sendJson(res, 502, { ok: false, error: error.message });
      }
      return;
    }

    if (route === 'POST /api/settings') {
      const body = await readBody(req);
      if (body?.groupChatId !== undefined) {
        store.setGroupChatId(String(body.groupChatId).trim());
        store.log('info', null, 'شناسهٔ گروه به‌روزرسانی شد');
      }
      sendJson(res, 200, { ok: true, groupChatId: service.groupChatId() });
      return;
    }

    const botMatch = url.pathname.match(/^\/api\/bots\/([a-z0-9_-]+)\/(active|test|health|commands|send)$/);
    if (botMatch && req.method === 'POST') {
      const [, id, action] = botMatch;
      let bot;
      try {
        bot = service.bot(id);
      } catch (error) {
        sendJson(res, 404, { ok: false, error: error.message });
        return;
      }
      const body = await readBody(req);

      try {
        if (action === 'active') {
          const active = body?.active !== false;
          const result = await service.setActive(bot.id, active);
          sendJson(res, 200, { ok: true, ...result });
          return;
        }
        if (action === 'health') {
          const health = await service.health(bot.id, { force: true });
          sendJson(res, 200, { ok: true, health });
          return;
        }
        if (action === 'test') {
          const text =
            String(body?.text || '').trim() ||
            `🔔 پیام آزمایشی از داشبورد — ${new Date().toLocaleString('fa-IR')}`;
          const sent = await service.sendAs(bot.id, text);
          sendJson(res, 200, { ok: true, messageId: sent?.message_id ?? null });
          return;
        }
        if (action === 'send') {
          const text = String(body?.text || '').trim();
          if (!text) {
            sendJson(res, 400, { ok: false, error: 'متن خالی است' });
            return;
          }
          const sent = await service.sendAs(bot.id, text);
          sendJson(res, 200, { ok: true, messageId: sent?.message_id ?? null });
          return;
        }
        if (action === 'commands') {
          const commands = Array.isArray(body?.commands) ? body.commands : [];
          const cleaned = commands
            .map((item) => ({
              command: String(item?.command || '').replace(/^\//, '').trim().toLowerCase(),
              description: String(item?.description || '').trim() || 'بدون توضیح',
            }))
            .filter((item) => /^[a-z0-9_]{1,32}$/.test(item.command))
            .slice(0, 20);
          if (!cleaned.length) {
            sendJson(res, 400, { ok: false, error: 'هیچ دستور معتبری ارسال نشد' });
            return;
          }
          await service.api(bot).setMyCommands(cleaned);
          store.setCommands(bot.id, cleaned);
          store.log('info', bot.id, `${cleaned.length} دستور برای ربات ثبت شد`);
          sendJson(res, 200, { ok: true, commands: cleaned });
          return;
        }
      } catch (error) {
        store.log('error', bot.id, error.message);
        sendJson(res, 502, { ok: false, error: error.message });
        return;
      }
    }

    sendJson(res, 404, { ok: false, error: 'مسیر پیدا نشد' });
  }

  const server = http.createServer((req, res) => {
    securityHeaders(res);
    const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);

    if (url.pathname.startsWith('/api/')) {
      handleApi(req, res, url).catch((error) => {
        logger.error?.(error);
        sendJson(res, 500, { ok: false, error: error.message });
      });
      return;
    }

    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.writeHead(405).end('method not allowed');
      return;
    }

    // صفحهٔ ورود عمومی است؛ بقیهٔ فایل‌ها هم بدون رمز مشکلی ندارند چون دادهٔ حساسی ندارند.
    serveStatic(req, res, url.pathname);
  });

  server.on('close', () => {
    try {
      store.flush();
    } catch {
      /* ignore */
    }
  });

  return server;
}
