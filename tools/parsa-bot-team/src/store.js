import fs from 'node:fs';
import path from 'node:path';
import { dataDir } from './config.js';

const LOG_LIMIT = 250;

function emptyState() {
  return {
    version: 1,
    settings: { groupChatId: '', offset: 0, updatedAt: null },
    bots: {},
    logs: [],
  };
}

function botState() {
  return {
    enabled: true,
    pausedWebhookUrl: null,
    pausedAt: null,
    commands: null,
    stats: { sent: 0, routed: 0, errors: 0, lastActivityAt: null },
  };
}

/**
 * وضعیت پایدار (JSON) با نوشتن اتمیک و debounce.
 * دو فرایند (داشبورد و هماهنگ‌کننده) هم‌زمان روی همین فایل کار می‌کنند؛
 * پس قبل از هر خواندنِ تازه، فایل دوباره بازخوانی می‌شود.
 */
export class Store {
  constructor({ file } = {}) {
    this.file = file || path.join(dataDir(), 'state.json');
    fs.mkdirSync(path.dirname(this.file), { recursive: true });
    this.data = emptyState();
    this._timer = null;
    this._load();
  }

  _load() {
    try {
      if (fs.existsSync(this.file)) {
        const parsed = JSON.parse(fs.readFileSync(this.file, 'utf8'));
        this.data = {
          ...emptyState(),
          ...parsed,
          settings: { ...emptyState().settings, ...(parsed.settings || {}) },
          bots: parsed.bots && typeof parsed.bots === 'object' ? parsed.bots : {},
          logs: Array.isArray(parsed.logs) ? parsed.logs : [],
        };
      }
    } catch (error) {
      // فایل خراب: کنار می‌گذاریم تا از صفر شروع شود، نه اینکه کل سرویس بخوابد.
      try {
        fs.renameSync(this.file, `${this.file}.broken-${Date.now()}`);
      } catch {
        /* ignore */
      }
      this.data = emptyState();
      this.log('warn', null, `فایل وضعیت خراب بود و بازنشانی شد (${error.message})`);
    }
  }

  reload() {
    this._load();
    return this;
  }

  _scheduleSave() {
    if (this._timer) return;
    this._timer = setTimeout(() => {
      this._timer = null;
      this.flush();
    }, 150);
    this._timer.unref?.();
  }

  flush() {
    if (this._timer) {
      clearTimeout(this._timer);
      this._timer = null;
    }
    this.data.settings.updatedAt = new Date().toISOString();
    const tmp = `${this.file}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(this.data, null, 2));
    fs.renameSync(tmp, this.file);
  }

  bot(id) {
    if (!this.data.bots[id]) this.data.bots[id] = botState();
    const entry = this.data.bots[id];
    entry.stats = { ...botState().stats, ...(entry.stats || {}) };
    return entry;
  }

  isEnabled(id) {
    return this.bot(id).enabled !== false;
  }

  setEnabled(id, enabled) {
    const entry = this.bot(id);
    entry.enabled = Boolean(enabled);
    entry.stats.lastActivityAt = new Date().toISOString();
    this._scheduleSave();
    return entry;
  }

  setPausedWebhook(id, url) {
    const entry = this.bot(id);
    entry.pausedWebhookUrl = url || null;
    entry.pausedAt = url ? new Date().toISOString() : null;
    this._scheduleSave();
    return entry;
  }

  setCommands(id, commands) {
    const entry = this.bot(id);
    entry.commands = Array.isArray(commands) ? commands : null;
    this._scheduleSave();
    return entry;
  }

  bump(id, field, amount = 1) {
    const entry = this.bot(id);
    entry.stats[field] = (Number(entry.stats[field]) || 0) + amount;
    entry.stats.lastActivityAt = new Date().toISOString();
    this._scheduleSave();
  }

  setOffset(offset) {
    this.data.settings.offset = Number(offset) || 0;
    this._scheduleSave();
  }

  getOffset() {
    return Number(this.data.settings.offset) || 0;
  }

  setGroupChatId(chatId) {
    this.data.settings.groupChatId = String(chatId || '');
    this._scheduleSave();
  }

  getGroupChatId() {
    return this.data.settings.groupChatId || '';
  }

  log(level, botId, text) {
    this.data.logs.unshift({
      at: new Date().toISOString(),
      level,
      botId: botId || null,
      text: String(text ?? ''),
    });
    if (this.data.logs.length > LOG_LIMIT) this.data.logs.length = LOG_LIMIT;
    this._scheduleSave();
  }

  logs(limit = 60) {
    return this.data.logs.slice(0, limit);
  }
}
