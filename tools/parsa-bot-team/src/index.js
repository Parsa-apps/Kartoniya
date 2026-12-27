#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { PROJECT_ROOT, botsFile, loadEnvFile, loadTeam } from './config.js';
import { Store } from './store.js';
import { TeamService } from './team.js';
import { Conductor } from './conductor.js';
import { createDashboardServer } from './dashboard.js';

const USAGE = `
تیم ربات‌های پارسا اپس

  node src/index.js dashboard            فقط داشبورد وب (پیش‌فرض)
  node src/index.js conductor            فقط ربات هماهنگ‌کننده (long polling)
  node src/index.js run                  هماهنگ‌کننده + داشبورد در یک فرایند
  node src/index.js health               بررسی سلامت همهٔ ربات‌ها
  node src/index.js doctor               بررسی پیش‌نیازها (توکن، گروه، مدیران)
  node src/index.js init                 ساخت bots.json از نمونه
  node src/index.js send <نقش> <متن>     ارسال پیام به‌جای یک ربات به گروه
`;

function bootstrap() {
  loadEnvFile();
  const team = loadTeam();
  const store = new Store();
  const service = new TeamService({ team, store });
  return { team, store, service };
}

function printHealth(list, team) {
  for (const item of list) {
    const bot = team.byId.get(item.id);
    const icon = item.ok ? '✅' : item.status === 'no_token' ? '⚙️' : '❌';
    const who = item.username ? ` ${item.username}` : '';
    console.log(`${icon} ${bot.emoji} ${bot.title.padEnd(10)} ${item.ok ? 'آنلاین' : 'مشکل'}${who} — ${item.message}`);
  }
}

async function main() {
  const [command = 'dashboard', ...args] = process.argv.slice(2);

  if (command === 'help' || command === '--help' || command === '-h') {
    console.log(USAGE);
    return;
  }

  if (command === 'init') {
    const target = botsFile();
    if (fs.existsSync(target)) {
      console.log(`bots.json از قبل وجود دارد: ${target}`);
      return;
    }
    fs.copyFileSync(path.join(PROJECT_ROOT, 'bots.example.json'), target);
    if (!fs.existsSync(path.join(PROJECT_ROOT, '.env'))) {
      fs.copyFileSync(path.join(PROJECT_ROOT, '.env.example'), path.join(PROJECT_ROOT, '.env'));
      console.log('فایل .env هم از نمونه ساخته شد — توکن‌ها را داخلش بگذارید.');
    }
    console.log(`ساخته شد: ${target}`);
    return;
  }

  if (command === 'health' || command === 'doctor') {
    const { team, store, service } = bootstrap();
    if (command === 'doctor') {
      const checks = await service.doctor();
      for (const check of checks) console.log(`${check.ok ? '✅' : '⚠️'} ${check.name} — ${check.detail}`);
      if (checks.some((check) => /اتصال به تلگرام/.test(check.detail))) {
        console.log(
          [
            '',
            '🔌 این سرور نمی‌تواند به api.telegram.org وصل شود. به ترتیب بررسی کنید:',
            '   1) curl -sS -m 10 -o /dev/null -w "%{http_code}\\n" https://api.telegram.org',
            '      اگر عدد نداد یا تایم‌اوت شد، شبکه/فیلترینگ مانع است.',
            '   2) DNS:  getent hosts api.telegram.org',
            '   3) اگر پروکسی دارید (Node 24+):',
            '      HTTPS_PROXY=http://127.0.0.1:8080 NODE_USE_ENV_PROXY=1 npm run doctor',
            '   4) یا آدرس یک Bot API در دسترس را بدهید:',
            '      TELEGRAM_API_BASE=https://your-proxy.example.com',
            '',
            '   راهنمای کامل: docs/RAHNAMA-FA.md → «سرور به تلگرام وصل نمی‌شود»',
          ].join('\n'),
        );
      }
      console.log(`\nفایل تنظیمات: ${team.file}`);
    } else {
      printHealth(await service.healthAll({ force: true }), team);
    }
    store.flush();
    return;
  }

  if (command === 'send') {
    const [role, ...rest] = args;
    const text = rest.join(' ').trim();
    if (!role || !text) {
      console.log('استفاده: node src/index.js send <نقش> <متن>');
      process.exitCode = 1;
      return;
    }
    const { store, service, team } = bootstrap();
    const bot = team.bots.find((b) => b.id === role.toLowerCase() || b.aliases.includes(role.toLowerCase()));
    if (!bot) {
      console.error(`نقشی با نام «${role}» نیست.`);
      process.exitCode = 1;
      return;
    }
    const sent = await service.sendAs(bot.id, text);
    store.flush();
    console.log(`ارسال شد (message_id=${sent?.message_id ?? '?'})`);
    return;
  }

  if (!['dashboard', 'conductor', 'run'].includes(command)) {
    console.log(USAGE);
    process.exitCode = 1;
    return;
  }

  const { team, store, service } = bootstrap();

  if (!team.conductorToken && command !== 'dashboard') {
    console.error('⛔️ CONDUCTOR_TOKEN تنظیم نشده است. فایل .env را کامل کنید (نمونه: .env.example).');
    process.exitCode = 1;
    return;
  }
  if (!team.adminUserIds.length) {
    console.warn('⚠️ ADMIN_USER_IDS خالی است — هر عضو گروه می‌تواند دستور مدیریتی بدهد.');
  }
  if (!service.groupChatId()) {
    console.warn('⚠️ GROUP_CHAT_ID تنظیم نشده — با دستور /id در گروه آن را پیدا کنید.');
  }

  let conductor = null;
  if (command === 'conductor' || command === 'run') {
    conductor = new Conductor({ team, store, service });
  }

  let server = null;
  if (command === 'dashboard' || command === 'run') {
    server = createDashboardServer({ team, store, service, logger: console });
    const port = Number(process.env.DASHBOARD_PORT || 8787);
    const host = process.env.DASHBOARD_HOST || '0.0.0.0';
    await new Promise((resolve, reject) => {
      server.once('error', reject);
      server.listen(port, host, resolve);
    });
    const passwordSet = Boolean(process.env.DASHBOARD_PASSWORD?.trim());
    console.log(`🖥  داشبورد: http://${host === '0.0.0.0' ? 'localhost' : host}:${port}`);
    if (!passwordSet && process.env.DEV_ALLOW_NO_PASSWORD !== '1') {
      console.warn('⚠️ DASHBOARD_PASSWORD تنظیم نشده؛ ورود به داشبورد ممکن نیست تا رمز بگذارید.');
    }
  }

  const shutdown = (signal) => {
    console.log(`\n${signal} — در حال خاموشی…`);
    conductor?.stop();
    store.flush();
    server?.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 1500).unref();
  };
  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));

  if (conductor) {
    conductor
      .start({ onReady: (me) => console.log(`🤖 هماهنگ‌کننده آماده است: @${me.username}`) })
      .catch((error) => {
        console.error(`خطای هماهنگ‌کننده: ${error.message}`);
        store.flush();
        process.exit(1);
      });
  }
}

main().catch((error) => {
  console.error(`❌ ${error.message}`);
  process.exitCode = 1;
});
