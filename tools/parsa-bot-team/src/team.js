import { TelegramApi, splitMessage } from './telegram.js';

const HEALTH_TTL_MS = 60_000;

/**
 * لایهٔ مشترک بین ربات هماهنگ‌کننده و داشبورد:
 * سلامت، روشن/خاموش کردن، ارسال به‌جای هر ربات و ارسال همگانی.
 */
export class TeamService {
  constructor({ team, store, apiFactory, healthTtlMs = HEALTH_TTL_MS, clock = () => Date.now() }) {
    this.team = team;
    this.store = store;
    this.apiFactory = apiFactory || ((token) => new TelegramApi(token));
    this.healthTtlMs = healthTtlMs;
    this.clock = clock;
    this._apis = new Map();
    this._health = new Map();
    this._conductorApi = null;
  }

  bot(id) {
    const bot = this.team.byId.get(String(id).toLowerCase());
    if (!bot) throw new Error(`ربات «${id}» در فهرست نیست`);
    return bot;
  }

  api(bot) {
    if (!bot.token) throw new Error(`توکن ربات «${bot.id}» تنظیم نشده است (${bot.tokenEnv})`);
    if (!this._apis.has(bot.id)) this._apis.set(bot.id, this.apiFactory(bot.token));
    return this._apis.get(bot.id);
  }

  conductorApi() {
    if (!this.team.conductorToken) {
      throw new Error('توکن ربات هماهنگ‌کننده تنظیم نشده است (CONDUCTOR_TOKEN)');
    }
    if (!this._conductorApi) this._conductorApi = this.apiFactory(this.team.conductorToken);
    return this._conductorApi;
  }

  groupChatId() {
    return this.store.getGroupChatId() || this.team.groupChatId;
  }

  /** فهرست ربات‌ها با وضعیت ذخیره‌شده و آخرین سلامت */
  list() {
    return this.team.bots.map((bot) => {
      const state = this.store.bot(bot.id);
      const health = this._health.get(bot.id) || null;
      return {
        id: bot.id,
        title: bot.title,
        role: bot.role,
        emoji: bot.emoji,
        aliases: bot.aliases,
        hasToken: bot.hasToken,
        tokenEnv: bot.tokenEnv,
        relayUrl: bot.relayUrl,
        enabled: state.enabled !== false,
        pausedWebhookUrl: state.pausedWebhookUrl || null,
        stats: state.stats,
        health,
      };
    });
  }

  async health(id, { force = false } = {}) {
    const bot = this.bot(id);
    const cached = this._health.get(bot.id);
    if (!force && cached && this.clock() - cached.atMs < this.healthTtlMs) return cached;

    const base = {
      atMs: this.clock(),
      ok: false,
      status: 'unknown',
      message: '',
      username: null,
      webhookUrl: null,
      pendingUpdates: 0,
      lastErrorAt: null,
    };

    if (!bot.hasToken) {
      const result = {
        ...base,
        status: 'no_token',
        message: `توکن تنظیم نشده — ${bot.tokenEnv} را در .env بگذارید`,
      };
      this._health.set(bot.id, result);
      return result;
    }

    try {
      const api = this.api(bot);
      const me = await api.getMe({ timeoutMs: 8000 });
      let webhookUrl = null;
      let pendingUpdates = 0;
      try {
        const info = await api.getWebhookInfo({ timeoutMs: 8000 });
        webhookUrl = info?.url || null;
        pendingUpdates = Number(info?.pending_update_count || 0);
      } catch {
        /* اطلاعات webhook اختیاری است */
      }
      const result = {
        ...base,
        ok: true,
        status: webhookUrl ? 'webhook' : 'polling',
        message: webhookUrl ? 'متصل (webhook)' : 'متصل (بدون webhook)',
        username: me?.username ? `@${me.username}` : null,
        telegramId: me?.id ?? null,
        webhookUrl,
        pendingUpdates,
      };
      this._health.set(bot.id, result);
      return result;
    } catch (error) {
      const result = { ...base, status: 'error', message: error.message, lastErrorAt: new Date(this.clock()).toISOString() };
      this._health.set(bot.id, result);
      this.store.log('error', bot.id, `سلامت: ${error.message}`);
      return result;
    }
  }

  async healthAll({ force = false } = {}) {
    const results = await Promise.all(
      this.team.bots.map(async (bot) => ({ id: bot.id, ...(await this.health(bot.id, { force })) })),
    );
    return results;
  }

  /** ربات را در لایهٔ هماهنگ‌کننده روشن/خاموش می‌کند و در صورت امکان webhook را هم می‌بندد. */
  async setActive(id, active) {
    const bot = this.bot(id);
    const notes = [];
    if (active) {
      this.store.setEnabled(bot.id, true);
      const paused = this.store.bot(bot.id).pausedWebhookUrl;
      if (paused && bot.hasToken) {
        try {
          await this.api(bot).setWebhook(paused);
          notes.push('webhook دوباره فعال شد');
        } catch (error) {
          notes.push(`فعال‌سازی webhook ناموفق: ${error.message}`);
        }
      }
      this.store.setPausedWebhook(bot.id, null);
      this.store.log('info', bot.id, 'روشن شد');
    } else {
      this.store.setEnabled(bot.id, false);
      if (bot.hasToken) {
        try {
          const info = await this.api(bot).getWebhookInfo({ timeoutMs: 8000 });
          if (info?.url) {
            this.store.setPausedWebhook(bot.id, info.url);
            await this.api(bot).deleteWebhook();
            notes.push('webhook موقتاً حذف شد؛ با روشن کردن دوباره برمی‌گردد');
          } else {
            notes.push('این ربات منتظر webhook نیست؛ فقط مسیردهی هماهنگ‌کننده خاموش شد');
          }
        } catch (error) {
          notes.push(`بستن webhook ناموفق: ${error.message}`);
        }
      }
      this.store.log('warn', bot.id, 'خاموش شد');
    }
    return { ok: true, id: bot.id, enabled: active, notes };
  }

  /** ارسال پیام به‌جای یک ربات مشخص */
  async sendAs(id, text, { chatId, parseMode } = {}) {
    const bot = this.bot(id);
    const target = chatId || this.groupChatId();
    if (!target) throw new Error('GROUP_CHAT_ID تنظیم نشده است');
    if (!this.store.isEnabled(bot.id)) throw new Error(`ربات «${bot.title}» خاموش است`);
    const api = this.api(bot);
    const extra = { link_preview_options: { is_disabled: true } };
    if (parseMode) extra.parse_mode = parseMode;
    const parts = splitMessage(text, this.team.messageLimit);
    let sent = null;
    for (const part of parts) {
      sent = await api.sendMessage(target, part, extra);
      this.store.bump(bot.id, 'sent');
    }
    return sent;
  }

  /** ارسال همگانی با ربات هماهنگ‌کننده */
  async broadcast(text, { chatId } = {}) {
    const target = chatId || this.groupChatId();
    if (!target) throw new Error('GROUP_CHAT_ID تنظیم نشده است');
    const api = this.conductorApi();
    const parts = splitMessage(text, this.team.messageLimit);
    let sent = null;
    for (const part of parts) {
      sent = await api.sendMessage(target, part, { link_preview_options: { is_disabled: true } });
    }
    this.store.log('info', null, 'ارسال همگانی انجام شد');
    return sent;
  }

  /** بازرسي وضعيت كلي گروه/ربات‌ها براي CLI */
  async doctor() {
    const checks = [];
    checks.push({
      name: 'توکن هماهنگ‌کننده',
      ok: Boolean(this.team.conductorToken),
      detail: this.team.conductorToken ? 'تنظیم شده' : 'CONDUCTOR_TOKEN خالی است',
    });
    checks.push({
      name: 'شناسهٔ گروه',
      ok: Boolean(this.groupChatId()),
      detail: this.groupChatId() || 'GROUP_CHAT_ID خالی است (با /id در گروه پیدا کنید)',
    });
    checks.push({
      name: 'مدیران مجاز',
      ok: this.team.adminUserIds.length > 0,
      detail: this.team.adminUserIds.length
        ? `${this.team.adminUserIds.length} کاربر`
        : 'خالی است — هر عضو گروه می‌تواند دستور مدیریتی بدهد',
    });
    for (const bot of this.team.bots) {
      const health = await this.health(bot.id, { force: true });
      checks.push({
        name: `${bot.emoji} ${bot.title}`,
        ok: health.ok,
        detail: health.ok ? `${health.username || ''} ${health.message}`.trim() : health.message,
      });
    }
    return checks;
  }
}
