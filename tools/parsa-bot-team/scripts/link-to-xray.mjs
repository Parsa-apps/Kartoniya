#!/usr/bin/env node
/**
 * لینک اشتراک VLESS را به کانفیگ کلاینت Xray تبدیل می‌کند، با HTTP inbound محلی
 * تا ربات‌ها بتوانند از تونل استفاده کنند.
 *
 *   node scripts/link-to-xray.mjs "vless://..."           # نمایش کانفیگ
 *   node scripts/link-to-xray.mjs "vless://..." --write   # نوشتن در xray-client.json
 *   node scripts/link-to-xray.mjs "vless://..." --install # نصب مستقیم (نیاز به sudo)
 */
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { parseShareLink, buildXrayConfig, describe } from '../src/link-parser.js';

const args = process.argv.slice(2);
const link = args.find((a) => !a.startsWith('--'));
const doWrite = args.includes('--write');
const doInstall = args.includes('--install');
const httpPort = Number((args.find((a) => a.startsWith('--http-port=')) || '').split('=')[1] || 10809);
const socksPort = Number((args.find((a) => a.startsWith('--socks-port=')) || '').split('=')[1] || 10808);

const t = {
  ok: (s) => `\x1b[32m✓\x1b[0m ${s}`,
  warn: (s) => `\x1b[33m!\x1b[0m ${s}`,
  bad: (s) => `\x1b[31m✗\x1b[0m ${s}`,
};

if (!link) {
  console.error(`
استفاده:
  node scripts/link-to-xray.mjs "vless://uuid@host:port?type=tcp&security=reality&...#name"
  node scripts/link-to-xray.mjs "ss://base64(method:password)@host:port#name"
  node scripts/link-to-xray.mjs "<link>" --write
  node scripts/link-to-xray.mjs "<link>" --install

لینک را در ترمینال خودتان بگذارید (بین دو " قرار دهید) — آن را در چت یا جای عمومی نفرستید.
`);
  process.exit(1);
}

try {
  const parsed = parseShareLink(link);
  const config = buildXrayConfig(parsed, { httpPort, socksPort });

  console.log(t.ok(`لینک خوانده شد: ${describe(parsed)}`));
  console.log(t.ok(`inbound ها: socks 127.0.0.1:${socksPort} · http 127.0.0.1:${httpPort}`));

  const outFile = path.resolve(process.cwd(), 'xray-client.json');
  const json = `${JSON.stringify(config, null, 2)}\n`;

  if (doInstall) {
    const target = '/usr/local/etc/xray/config.json';
    if (fs.existsSync(target)) {
      const backup = `${target}.backup-${Date.now()}`;
      execFileSync('sudo', ['cp', target, backup]);
      console.log(t.warn(`نسخهٔ قبلی ذخیره شد: ${backup}`));
    }
    execFileSync('sh', ['-c', `sudo tee ${target} >/dev/null <<'XRAYEOF'\n${json}XRAYEOF`]);
    execFileSync('sudo', ['systemctl', 'restart', 'xray']);
    console.log(t.ok(`نصب شد در ${target} و سرویس xray ری‌استارت شد`));
  } else if (doWrite) {
    fs.writeFileSync(outFile, json);
    console.log(t.ok(`نوشته شد: ${outFile}`));
    console.log(`  نصب:  sudo cp ${outFile} /usr/local/etc/xray/config.json && sudo systemctl restart xray`);
  } else {
    console.log('\n── کانفیگ ──');
    console.log(json);
  }

  console.log('\n── قدم بعد ──');
  console.log(`1) تست تونل:
   curl -sS -m 15 --proxy http://127.0.0.1:${httpPort} -o /dev/null -w "%{http_code}\\n" https://api.telegram.org
   (باید 404 یا 200 بدهد، نه 000)

2) در .env بگذارید:
   HTTPS_PROXY=http://127.0.0.1:${httpPort}
   NODE_USE_ENV_PROXY=1

3) بررسی:
   HTTPS_PROXY=http://127.0.0.1:${httpPort} NODE_USE_ENV_PROXY=1 npm run doctor
`);
} catch (error) {
  console.error(t.bad(error.message));
  process.exit(1);
}
