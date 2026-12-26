import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));

/** ریشهٔ پروژه (tools/parsa-bot-team) */
export const PROJECT_ROOT = path.resolve(HERE, '..');

export function dataDir() {
  const custom = process.env.DATA_DIR?.trim();
  return custom ? path.resolve(custom) : path.join(PROJECT_ROOT, 'data');
}

export function botsFile() {
  const custom = process.env.BOTS_FILE?.trim();
  return custom ? path.resolve(custom) : path.join(PROJECT_ROOT, 'bots.json');
}

/**
 * خوانندهٔ سادهٔ فایل .env — بدون وابستگی بیرونی.
 * مقادیری که از قبل در محیط تعریف شده‌اند را بازنویسی نمی‌کند.
 */
export function loadEnvFile(file = path.join(PROJECT_ROOT, '.env')) {
  if (!fs.existsSync(file)) return false;
  const text = fs.readFileSync(file, 'utf8');
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq === -1) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"') && value.length > 1) ||
      (value.startsWith("'") && value.endsWith("'") && value.length > 1)
    ) {
      value = value.slice(1, -1);
    }
    if (key && process.env[key] === undefined) process.env[key] = value;
  }
  return true;
}

const SLUG = /^[a-z][a-z0-9_-]{1,31}$/;

export function normalizeBot(raw, env = process.env) {
  if (!raw || typeof raw !== 'object') throw new Error('bot must be an object');
  const id = String(raw.id ?? '').trim().toLowerCase();
  if (!SLUG.test(id)) {
    throw new Error(`شناسهٔ ربات نامعتبر است: «${raw.id}» (فقط حروف کوچک انگلیسی، عدد، - و _)`);
  }
  const tokenEnv = String(raw.tokenEnv || `BOT_${id.toUpperCase()}_TOKEN`).trim();
  const aliases = (Array.isArray(raw.aliases) ? raw.aliases : [id])
    .map((a) => String(a).trim().toLowerCase())
    .filter(Boolean);
  const relayUrl = String(raw.relayUrl || '').trim();
  if (relayUrl && !/^https?:\/\//i.test(relayUrl)) {
    throw new Error(`relayUrl ربات «${id}» باید با http:// یا https:// شروع شود`);
  }
  const token = String(env[tokenEnv] || '').trim();
  return {
    id,
    title: String(raw.title || id),
    role: String(raw.role || raw.title || id),
    emoji: String(raw.emoji || '🤖'),
    tokenEnv,
    aliases: [...new Set(aliases.length ? aliases : [id])],
    relayUrl,
    token,
    hasToken: Boolean(token),
  };
}

/**
 * تیم را از فایل تنظیمات می‌خواند. اگر فایل نبود، از نمونه ساخته می‌شود.
 */
export function loadTeam({ file = botsFile(), env = process.env, autoCreate = true } = {}) {
  let resolved = file;
  if (!fs.existsSync(resolved)) {
    const example = path.join(PROJECT_ROOT, 'bots.example.json');
    if (!autoCreate || !fs.existsSync(example)) {
      throw new Error(
        `فایل تنظیمات ربات‌ها پیدا نشد: ${resolved}\n` +
          'یک‌بار دستور «npm run init» را اجرا کنید یا bots.example.json را به bots.json کپی کنید.',
      );
    }
    fs.copyFileSync(example, resolved);
  }

  let raw;
  try {
    raw = JSON.parse(fs.readFileSync(resolved, 'utf8'));
  } catch (error) {
    throw new Error(`خواندن ${path.basename(resolved)} ناموفق بود: ${error.message}`);
  }

  const list = Array.isArray(raw.bots) ? raw.bots : [];
  if (!list.length) throw new Error('هیچ رباتی در فایل تنظیمات تعریف نشده است.');

  const bots = list.map((item) => normalizeBot(item, env));
  const ids = new Set();
  const aliasOwner = new Map();
  for (const bot of bots) {
    if (ids.has(bot.id)) throw new Error(`شناسهٔ تکراری: ${bot.id}`);
    ids.add(bot.id);
    for (const alias of bot.aliases) {
      const owner = aliasOwner.get(alias);
      if (owner && owner !== bot.id) {
        throw new Error(`نام‌مستعار «${alias}» هم برای ${owner} و هم ${bot.id} ثبت شده است.`);
      }
      aliasOwner.set(alias, bot.id);
    }
  }

  const groupChatId = String(env.GROUP_CHAT_ID || raw.groupChatId || '').trim();
  const adminUserIds = String(env.ADMIN_USER_IDS || (raw.adminUserIds || []).join(','))
    .split(',')
    .map((x) => Number(x.trim()))
    .filter((x) => Number.isFinite(x) && x > 0);

  return {
    file: resolved,
    bots,
    byId: new Map(bots.map((b) => [b.id, b])),
    groupChatId,
    adminUserIds,
    conductorToken: String(env.CONDUCTOR_TOKEN || '').trim(),
    messageLimit: Number(env.MESSAGE_LIMIT || 3800),
  };
}
