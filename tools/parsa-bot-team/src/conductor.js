import { splitMessage } from './telegram.js';

export const MANAGEMENT_COMMANDS = new Set([
  'start',
  'help',
  'bots',
  'roles',
  'status',
  'health',
  'on',
  'off',
  'ask',
  'broadcast',
  'say',
  'id',
  'chatid',
  'echo',
  'report',
]);

/** «/ask@MyBot design متن» → { command:'ask', addressedTo:'mybot', rest:'design متن' } */
export function parseCommand(text) {
  const trimmed = String(text ?? '').trim();
  if (!trimmed.startsWith('/')) return null;
  const head = trimmed.split(/\s+/)[0];
  let command = head.slice(1).toLowerCase();
  let addressedTo = null;
  const at = command.indexOf('@');
  if (at !== -1) {
    addressedTo = command.slice(at + 1);
    command = command.slice(0, at);
  }
  if (!command) return null;
  return {
    command,
    addressedTo,
    rest: trimmed.slice(head.length).trim(),
    raw: trimmed,
  };
}

/**
 * تشخیص این‌که پیام برای کدام ربات است.
 * حالت‌های پشتیبانی‌شده: «/design متن»، «design: متن»، «گرافیک: متن».
 */
export function resolveRoute(text, team) {
  const source = String(text ?? '').trim();
  if (!source) return null;

  const parsed = parseCommand(source);
  if (parsed) {
    if (MANAGEMENT_COMMANDS.has(parsed.command)) return null;
    const bot = findBotByAlias(team, parsed.command);
    if (bot) return { bot, task: parsed.rest, via: 'command' };
    return null;
  }

  const prefixed = source.match(/^([^\s:]{2,24})\s*:\s*([\s\S]+)$/);
  if (prefixed) {
    const bot = findBotByAlias(team, prefixed[1]);
    if (bot) return { bot, task: prefixed[2].trim(), via: 'prefix' };
  }
  return null;
}

export function findBotByAlias(team, alias) {
  const needle = String(alias || '').trim().toLowerCase();
  if (!needle) return null;
  return (
    team.bots.find((bot) => bot.id === needle || bot.aliases.includes(needle)) || null
  );
}

export function helpText(team) {
  const roles = team.bots.map((bot) => `${bot.emoji} /${bot.aliases[0]} — ${bot.role}`).join('\n');
  return [
    '🧭 ربات هماهنگ‌کنندهٔ پارسا اپس',
    '',
    'کارها را به ربات درست بسپارید:',
    '• /ask <نقش> <متن>',
    '• یا مستقیم: /' + (team.bots[0]?.aliases[0] || 'design') + ' <متن>',
    '• یا «نقش: متن» مثل «گرافیک: یک لوگوی گرد»',
    '',
    'دستورهای مدیریتی:',
    '/bots — فهرست ربات‌ها و وضعیت روشن/خاموش',
    '/status — بررسی سلامت همهٔ ربات‌ها',
    '/on <نقش> | /off <نقش> — روشن یا خاموش کردن ربات (all برای همه)',
    '/say <نقش> <متن> — ارسال پیام به‌جای آن ربات در گروه',
    '/broadcast <متن> — اطلاعیهٔ هماهنگ‌کننده در گروه',
    '/id — شناسهٔ این گفتگو',
    '',
    'نقش‌ها:',
    roles,
  ].join('\n');
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

export class Conductor {
  constructor({ team, store, service, logger = console, pollTimeoutSec = 25 }) {
    this.team = team;
    this.store = store;
    this.service = service;
    this.logger = logger;
    this.pollTimeoutSec = pollTimeoutSec;
    this.running = false;
    this.me = null;
  }

  get authorizedAll() {
    return this.team.adminUserIds.length === 0;
  }

  isAdmin(userId) {
    return this.authorizedAll || this.team.adminUserIds.includes(Number(userId));
  }

  async start({ onReady } = {}) {
    const api = this.service.conductorApi();
    // در حالت polling نباید webhook فعال باشد، وگرنه تلگرام 409 می‌دهد.
    try {
      const info = await api.getWebhookInfo({ timeoutMs: 10_000 });
      if (info?.url) {
        await api.deleteWebhook();
        this.store.log('warn', null, 'webhook ربات هماهنگ‌کننده حذف شد تا polling کار کند');
      }
    } catch (error) {
      this.store.log('warn', null, `بررسی webhook هماهنگ‌کننده: ${error.message}`);
    }

    this.me = await api.getMe();
    this.running = true;
    this.store.log('info', null, `هماهنگ‌کننده @${this.me.username} روشن شد`);
    if (onReady) onReady(this.me);

    let backoff = 1000;
    while (this.running) {
      try {
        const updates = await api.getUpdates(
          {
            offset: this.store.getOffset(),
            timeout: this.pollTimeoutSec,
            allowed_updates: ['message', 'edited_message'],
          },
          { timeoutMs: (this.pollTimeoutSec + 15) * 1000 },
        );
        backoff = 1000;
        for (const update of updates || []) {
          this.store.setOffset(update.update_id + 1);
          try {
            await this.handleUpdate(update);
          } catch (error) {
            this.store.log('error', null, `پردازش پیام: ${error.message}`);
          }
        }
      } catch (error) {
        if (!this.running) break;
        this.store.log('error', null, `polling: ${error.message}`);
        await sleep(backoff);
        backoff = Math.min(backoff * 2, 30_000);
      }
    }
    return this.me;
  }

  stop() {
    this.running = false;
    this.store.log('info', null, 'هماهنگ‌کننده خاموش شد');
  }

  async reply(chatId, text, replyTo) {
    const api = this.service.conductorApi();
    let last = null;
    for (const part of splitMessage(text, this.team.messageLimit)) {
      last = await api.sendMessage(chatId, part, {
        ...(replyTo ? { reply_parameters: { message_id: replyTo, allow_sending_without_reply: true } } : {}),
        link_preview_options: { is_disabled: true },
        parse_mode: 'HTML',
      });
    }
    return last;
  }

  async handleUpdate(update) {
    const message = update.message || update.edited_message;
    if (!message || !message.text) return;
    if (message.from?.is_bot) return; // از حلقهٔ ربات‌ها جلوگیری می‌کند
    if (update.edited_message) return;

    const chatId = message.chat.id;
    const text = message.text.trim();

    const parsed = parseCommand(text);
    if (parsed) {
      if (parsed.command === 'id' || parsed.command === 'chatid') {
        await this.reply(
          chatId,
          `🆔 شناسهٔ این گفتگو:\n\`${chatId}\`\nنوع: ${message.chat.type}\n\nاین مقدار را در GROUP_CHAT_ID بگذارید.`,
          message.message_id,
        );
        return;
      }
      if (MANAGEMENT_COMMANDS.has(parsed.command)) {
        await this.handleManagement(parsed, message);
        return;
      }
    }

    const route = resolveRoute(text, this.team);
    if (route) {
      await this.routeTo(route.bot, route.task, { from: message.from, chatId, messageId: message.message_id });
    }
  }

  async handleManagement(parsed, message) {
    const chatId = message.chat.id;
    const replyTo = message.message_id;

    if (!this.isAdmin(message.from?.id)) {
      this.store.log('warn', message.from?.id, `تلاش غیرمجاز برای دستور /${parsed.command}`);
      await this.reply(chatId, '⛔️ این دستور فقط برای مدیران مجاز است.', replyTo);
      return;
    }

    switch (parsed.command) {
      case 'start':
      case 'help':
        await this.reply(chatId, helpText(this.team), replyTo);
        return;

      case 'bots':
      case 'roles': {
        const lines = this.service.list().map((bot) => {
          const status = bot.enabled ? '🟢 روشن' : '⚪️ خاموش';
          const token = bot.hasToken ? '' : ' · ⚠️ بدون توکن';
          return `${bot.emoji} <b>${escapeHtml(bot.title)}</b> — ${escapeHtml(bot.role)}\n   ${status}${token}\n   دکمه‌ها: ${bot.aliases.map((a) => '/' + escapeHtml(a)).join(' ')}`;
        });
        await this.reply(chatId, ['🤖 <b>تیم پارسا اپس</b>', '', ...lines].join('\n'), replyTo);
        return;
      }

      case 'status':
      case 'health': {
        await this.reply(chatId, '⏳ در حال بررسی سلامت ربات‌ها…', replyTo);
        const results = await this.service.healthAll({ force: true });
        const lines = results.map((item) => {
          const bot = this.team.byId.get(item.id);
          const icon = item.ok ? '✅' : item.status === 'no_token' ? '⚙️' : '❌';
          return `${icon} ${bot.emoji} ${bot.title}: ${item.message}`;
        });
        await this.reply(chatId, ['🩺 <b>گزارش سلامت</b>', '', ...lines].join('\n'), replyTo);
        return;
      }

      case 'on':
      case 'off': {
        const wantOn = parsed.command === 'on';
        const target = (parsed.rest || '').trim().toLowerCase();
        if (!target) {
          await this.reply(chatId, 'مثال: /off anim — یا /on all', replyTo);
          return;
        }
        const targets =
          target === 'all' || target === 'همه' ? this.team.bots.slice() : [findBotByAlias(this.team, target)].filter(Boolean);
        if (!targets.length) {
          await this.reply(chatId, `رباتی با نام «${target}» پیدا نشد. /bots را بزنید.`, replyTo);
          return;
        }
        const lines = [];
        for (const bot of targets) {
          const result = await this.service.setActive(bot.id, wantOn);
          const label = wantOn ? '🟢 روشن شد' : '⚪️ خاموش شد';
          lines.push(`${bot.emoji} ${bot.title}: ${label}${result.notes.length ? ` — ${result.notes.join('؛ ')}` : ''}`);
        }
        await this.reply(chatId, lines.join('\n'), replyTo);
        return;
      }

      case 'ask':
      case 'say': {
        const parts = parsed.rest.split(/\s+/);
        const alias = parts.shift();
        const rest = parsed.rest.slice(alias?.length || 0).trim();
        const bot = findBotByAlias(this.team, alias);
        if (!bot) {
          await this.reply(chatId, `نقش «${alias || ''}» پیدا نشد. /bots را بزنید.`, replyTo);
          return;
        }
        if (!rest) {
          await this.reply(chatId, 'متن درخواست خالی است. مثال: /ask dev دکمهٔ خرید را بساز', replyTo);
          return;
        }
        if (parsed.command === 'say') {
          await this.service.sendAs(bot.id, rest, { chatId });
          this.store.log('info', bot.id, 'ارسال مستقیم به‌جای ربات');
          return;
        }
        await this.routeTo(bot, rest, { from: message.from, chatId, messageId: replyTo });
        return;
      }

      case 'broadcast': {
        if (!parsed.rest) {
          await this.reply(chatId, 'متن اطلاعیه خالی است. مثال: /broadcast امشب نسخهٔ ۱٫۵ منتشر می‌شود', replyTo);
          return;
        }
        await this.service.broadcast(parsed.rest, { chatId });
        this.store.log('info', null, 'ارسال همگانی از گروه');
        return;
      }

      case 'echo':
        await this.reply(chatId, parsed.rest || '(خالی)', replyTo);
        return;

      case 'report': {
        const results = await this.service.healthAll();
        const online = results.filter((r) => r.ok).length;
        const disabled = this.service.list().filter((b) => !b.enabled).length;
        await this.reply(
          chatId,
          [
            '📊 <b>گزارش سریع</b>',
            '',
            `ربات‌های آنلاین: ${online} از ${results.length}`,
            `خاموش‌شده: ${disabled}`,
            `گروه: ${this.service.groupChatId() || 'تنظیم نشده'}`,
          ].join('\n'),
          replyTo,
        );
        return;
      }

      default:
        await this.reply(chatId, helpText(this.team), replyTo);
    }
  }

  async routeTo(bot, task, { from, chatId, messageId } = {}) {
    if (!task) {
      await this.reply(chatId, 'متن درخواست خالی است.', messageId);
      return;
    }
    if (!this.store.isEnabled(bot.id)) {
      await this.reply(chatId, `⚪️ ربات ${bot.emoji} <b>${bot.title}</b> الان خاموش است. با /on ${bot.aliases[0]} روشنش کنید.`, messageId);
      return;
    }

    const sender = from?.first_name || from?.username || 'عضو گروه';
    const header = `${bot.emoji} <b>${bot.role}</b> — درخواست از ${escapeHtml(sender)}:`;

    if (bot.relayUrl) {
      try {
        const response = await fetch(bot.relayUrl, {
          method: 'POST',
          headers: {
            'content-type': 'application/json',
            ...(process.env.RELAY_SECRET ? { 'x-relay-secret': process.env.RELAY_SECRET } : {}),
          },
          body: JSON.stringify({
            botId: bot.id,
            role: bot.role,
            task,
            chatId,
            groupChatId: this.service.groupChatId(),
            from: { id: from?.id ?? null, name: sender, username: from?.username ?? null },
            at: new Date().toISOString(),
          }),
          signal: AbortSignal.timeout(20_000),
        });
        if (!response.ok) throw new Error(`relay پاسخ ${response.status} داد`);
        this.store.bump(bot.id, 'routed');
        this.store.log('info', bot.id, 'درخواست به سرویس بیرونی تحویل شد');
        return;
      } catch (error) {
        this.store.bump(bot.id, 'errors');
        this.store.log('error', bot.id, `ارسال به relay: ${error.message}`);
        await this.reply(chatId, `⚠️ ارسال به سرویس ${bot.title} ناموفق بود: ${error.message}`, messageId);
        return;
      }
    }

    try {
      await this.service.sendAs(bot.id, `${header}\n\n${escapeHtml(task)}`, { chatId, parseMode: 'HTML' });
      this.store.bump(bot.id, 'routed');
      this.store.log('info', bot.id, 'درخواست در گروه ارسال شد');
      // حذف پیام «در حال ارسال» لازم نیست؛ خود پیام ربات کافی است.
      void messageId;
    } catch (error) {
      this.store.bump(bot.id, 'errors');
      this.store.log('error', bot.id, `ارسال درخواست: ${error.message}`);
      await this.reply(chatId, `⚠️ ربات ${bot.title} نتوانست پاسخ دهد: ${error.message}`, messageId);
    }
  }
}

export function escapeHtml(text) {
  return String(text ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}
