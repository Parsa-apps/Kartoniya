/**
 * تبدیل لینک اشتراک (VLESS / Shadowsocks) به کانفیگ کلاینت Xray
 * همراه با inbound های محلی socks + http تا Node بتواند از آن استفاده کند.
 */

const SUPPORTED_SCHEMES = ['vless', 'ss'];

const SS_METHODS = new Set([
  'aes-128-gcm',
  'aes-256-gcm',
  'chacha20-ietf-poly1305',
  'xchacha20-ietf-poly1305',
  '2022-blake3-aes-128-gcm',
  '2022-blake3-aes-256-gcm',
  '2022-blake3-chacha20-poly1305',
]);

function decodeBase64(value) {
  const normalized = value.replace(/-/g, '+').replace(/_/g, '/').replace(/\s+/g, '');
  const padded = normalized + '='.repeat((4 - (normalized.length % 4)) % 4);
  const text = Buffer.from(padded, 'base64').toString('utf8');
  if (!text || text.includes('\uFFFD')) throw new Error('محتوای base64 لینک قابل خواندن نیست');
  return text;
}

function splitHostPort(hostPort) {
  const clean = hostPort.replace(/\/+$/, '');
  if (clean.startsWith('[')) {
    const end = clean.indexOf(']');
    if (end === -1) throw new Error('آدرس IPv6 نامعتبر است');
    return { address: clean.slice(1, end), port: Number(clean.slice(end + 1).replace(/^:/, '')) };
  }
  const colon = clean.lastIndexOf(':');
  if (colon === -1) throw new Error('پورت در لینک پیدا نشد');
  return { address: clean.slice(0, colon), port: Number(clean.slice(colon + 1)) };
}

export function parseShareLink(link) {
  const raw = String(link || '').trim();
  if (!raw) throw new Error('لینک خالی است');

  const scheme = raw.split('://')[0].toLowerCase();
  if (!SUPPORTED_SCHEMES.includes(scheme)) {
    throw new Error(
      `این نوع لینک پشتیبانی نمی‌شود: ${scheme}:// — پشتیبانی‌شده: vless:// و ss://\n` +
        'اگر vmess:// یا trojan:// داری، از پنل Xray یا اپ کلاینت، کانفیگ JSON بگیر.',
    );
  }

  return scheme === 'ss' ? parseSsLink(raw) : parseVlessLink(raw);
}

export function parseVlessLink(raw) {
  let url;
  try {
    url = new URL(raw);
  } catch {
    throw new Error('لینک قابل خواندن نیست؛ مطمئن شوید کامل کپی شده است');
  }

  const uuid = decodeURIComponent(url.username || '');
  const address = url.hostname;
  const port = Number(url.port || 443);
  if (!uuid) throw new Error('UUID در لینک پیدا نشد');
  if (!address) throw new Error('آدرس سرور در لینک پیدا نشد');
  if (!Number.isFinite(port) || port <= 0 || port > 65535) throw new Error('پورت لینک نامعتبر است');

  const p = url.searchParams;
  const type = (p.get('type') || 'tcp').toLowerCase();
  const security = (p.get('security') || (port === 443 ? 'tls' : 'none')).toLowerCase();
  const flow = p.get('flow') || '';
  const sni = p.get('sni') || p.get('host') || address;
  const fp = p.get('fp') || 'chrome';
  const pbk = p.get('pbk') || '';
  const sid = p.get('sid') || '';
  const spx = p.get('spx') || '/';
  const path = p.get('path') || '/';
  const host = p.get('host') || sni;
  const serviceName = p.get('serviceName') || '';
  const alpn = p.get('alpn') || '';

  if (security === 'reality' && !pbk) {
    throw new Error('لینک reality است ولی پارامتر pbk (publicKey) ندارد — لینک را کامل کپی کنید');
  }
  if (!['tcp', 'ws', 'grpc', 'httpupgrade'].includes(type)) {
    throw new Error(`نوع شبکهٔ «${type}» پشتیبانی نمی‌شود (tcp/ws/grpc/httpupgrade)`);
  }

  return {
    protocol: 'vless',
    uuid,
    address,
    port,
    type,
    security,
    flow,
    sni,
    fp,
    pbk,
    sid,
    spx,
    path,
    host,
    serviceName,
    alpn,
  };
}

export function parseSsLink(raw) {
  const withoutFragment = raw.split('#')[0];
  const queryIndex = withoutFragment.indexOf('?');
  const query = queryIndex === -1 ? '' : withoutFragment.slice(queryIndex + 1);
  const body = queryIndex === -1 ? withoutFragment : withoutFragment.slice(0, queryIndex);

  if (/[?&]plugin=/i.test(`?${query}`)) {
    throw new Error(
      'این کانفیگ Shadowsocks به plugin نیاز دارد (obfs / v2ray-plugin) که پشتیبانی نمی‌شود؛ کانفیگ بدون plugin بگیر.',
    );
  }

  const payload = body.slice('ss://'.length);
  const at = payload.lastIndexOf('@');

  let userinfo = '';
  let hostPort = '';

  if (at === -1) {
    // قالب قدیمی: کل بدنه base64 است: method:password@host:port
    const decoded = decodeBase64(payload);
    const innerAt = decoded.lastIndexOf('@');
    if (innerAt === -1) throw new Error('لینک ss نامعتبر است');
    userinfo = decoded.slice(0, innerAt);
    hostPort = decoded.slice(innerAt + 1);
  } else {
    const rawUser = payload.slice(0, at);
    hostPort = payload.slice(at + 1);
    // SIP002: userinfo معمولاً base64 (method:password) است، ولی بعضی لینک‌ها ساده‌اند.
    // اول تلاش می‌کنیم base64 را بخوانیم؛ اگر نتیجه method:password نبود، متن ساده فرض می‌شود.
    let decoded = null;
    try {
      decoded = decodeBase64(rawUser);
    } catch {
      decoded = null;
    }
    userinfo = decoded && decoded.includes(':') ? decoded : decodeURIComponent(rawUser);
  }

  const sep = userinfo.indexOf(':');
  if (sep === -1) throw new Error('method/password در لینک ss پیدا نشد');
  const method = userinfo.slice(0, sep).trim().toLowerCase();
  const password = userinfo.slice(sep + 1);
  if (!method || !password) throw new Error('method یا password در لینک ss خالی است');
  if (!SS_METHODS.has(method)) {
    throw new Error(`رمزنگاری «${method}» پشتیبانی نمی‌شود. مجاز: ${[...SS_METHODS].join(', ')}`);
  }

  const { address, port } = splitHostPort(hostPort);
  if (!address) throw new Error('آدرس سرور در لینک پیدا نشد');
  if (!Number.isFinite(port) || port <= 0 || port > 65535) throw new Error('پورت لینک نامعتبر است');

  return { protocol: 'shadowsocks', method, password, address, port };
}

export function buildXrayConfig(parsed, { httpPort = 10809, socksPort = 10808, listen = '127.0.0.1' } = {}) {
  let proxyOutbound;
  let proxyTag;

  if (parsed.protocol === 'shadowsocks') {
    proxyTag = 'ss-out';
    proxyOutbound = {
      tag: proxyTag,
      protocol: 'shadowsocks',
      settings: {
        servers: [{ address: parsed.address, port: parsed.port, method: parsed.method, password: parsed.password }],
      },
      streamSettings: { network: 'tcp', security: 'none' },
    };
  } else {
    proxyTag = 'vless-out';
    proxyOutbound = {
      tag: proxyTag,
      protocol: 'vless',
      settings: { vnext: [{ address: parsed.address, port: parsed.port, users: [] }] },
      streamSettings: buildStreamSettings(parsed),
    };
    const user = { id: parsed.uuid, encryption: 'none' };
    if (parsed.flow && parsed.type === 'tcp' && parsed.security !== 'none') user.flow = parsed.flow;
    proxyOutbound.settings.vnext[0].users.push(user);
  }

  return {
    log: { loglevel: 'warning' },
    inbounds: [
      {
        tag: 'socks-in',
        listen,
        port: socksPort,
        protocol: 'socks',
        settings: { auth: 'noauth', udp: false },
      },
      { tag: 'http-in', listen, port: httpPort, protocol: 'http' },
    ],
    outbounds: [
      proxyOutbound,
      { tag: 'direct', protocol: 'freedom' },
    ],
    routing: {
      domainStrategy: 'AsIs',
      rules: [{ type: 'field', inboundTag: ['socks-in', 'http-in'], outboundTag: proxyTag }],
    },
  };
}

function buildStreamSettings(parsed) {
  const streamSettings = { network: parsed.type };

  if (parsed.security === 'reality') {
    streamSettings.security = 'reality';
    streamSettings.realitySettings = {
      serverName: parsed.sni,
      fingerprint: parsed.fp,
      publicKey: parsed.pbk,
      shortId: parsed.sid,
      spiderX: parsed.spx,
    };
  } else if (parsed.security === 'tls') {
    streamSettings.security = 'tls';
    streamSettings.tlsSettings = { serverName: parsed.sni };
    if (parsed.alpn) streamSettings.tlsSettings.alpn = parsed.alpn.split(',').map((s) => s.trim());
  } else {
    streamSettings.security = 'none';
  }

  if (parsed.type === 'ws' || parsed.type === 'httpupgrade') {
    streamSettings[`${parsed.type}Settings`] = { path: parsed.path, headers: { Host: parsed.host } };
  } else if (parsed.type === 'grpc') {
    streamSettings.grpcSettings = { serviceName: parsed.serviceName };
  }

  return streamSettings;
}

/** بازتاب امن اطلاعات: UUID/رمز کامل نشان داده نمی‌شود */
export function describe(parsed) {
  if (parsed.protocol === 'shadowsocks') {
    return `${parsed.address}:${parsed.port} · ss/${parsed.method}`;
  }
  const shortUuid = parsed.uuid.length > 8 ? `${parsed.uuid.slice(0, 4)}…${parsed.uuid.slice(-4)}` : '***';
  return `${parsed.address}:${parsed.port} · ${parsed.type}/${parsed.security} · uuid ${shortUuid}`;
}
