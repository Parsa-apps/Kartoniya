/**
 * تبدیل لینک اشتراک VLESS به کانفیگ کلاینت Xray
 * همراه با inbound های محلی socks + http تا Node بتواند از آن استفاده کند.
 */

const SUPPORTED = ['vless'];

export function parseShareLink(link) {
  const raw = String(link || '').trim();
  if (!raw) throw new Error('لینک خالی است');

  const scheme = raw.split('://')[0].toLowerCase();
  if (!SUPPORTED.includes(scheme)) {
    throw new Error(
      `این نوع لینک پشتیبانی نمی‌شود: ${scheme}:// — فعلاً فقط vless:// (اگر vmess/ss داری، از پنل Xray یا 3x-ui ایمپورت کن)`,
    );
  }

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

  return { uuid, address, port, type, security, flow, sni, fp, pbk, sid, spx, path, host, serviceName, alpn };
}

export function buildXrayConfig(parsed, { httpPort = 10809, socksPort = 10808, listen = '127.0.0.1' } = {}) {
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

  const user = { id: parsed.uuid, encryption: 'none' };
  if (parsed.flow && parsed.type === 'tcp' && parsed.security !== 'none') user.flow = parsed.flow;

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
      {
        tag: 'http-in',
        listen,
        port: httpPort,
        protocol: 'http',
      },
    ],
    outbounds: [
      {
        tag: 'vless-out',
        protocol: 'vless',
        settings: {
          vnext: [{ address: parsed.address, port: parsed.port, users: [user] }],
        },
        streamSettings,
      },
      { tag: 'direct', protocol: 'freedom' },
    ],
    routing: {
      domainStrategy: 'AsIs',
      rules: [{ type: 'field', inboundTag: ['socks-in', 'http-in'], outboundTag: 'vless-out' }],
    },
  };
}

/** بازتاب امن اطلاعات: UUID فقط ناقص نشان داده می‌شود */
export function describe(parsed) {
  const shortUuid = parsed.uuid.length > 8 ? `${parsed.uuid.slice(0, 4)}…${parsed.uuid.slice(-4)}` : '***';
  return `${parsed.address}:${parsed.port} · ${parsed.type}/${parsed.security} · uuid ${shortUuid}`;
}
