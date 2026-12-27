/**
 * کلاینت سبک Bot API — بدون وابستگی بیرونی، فقط fetch داخلی Node.
 */

export const DEFAULT_API_BASE = 'https://api.telegram.org';

export class TelegramError extends Error {
  constructor(method, description, code = 0) {
    super(`${method}: ${description}`);
    this.name = 'TelegramError';
    this.method = method;
    this.description = description;
    this.code = code;
  }

  /** اگر تلگرام گفته باشد ربات توسط کاربر بلاک شده است */
  get blocked() {
    return this.code === 403;
  }

  get rateLimited() {
    return this.code === 429;
  }
}

export function apiBase(env = process.env) {
  return String(env.TELEGRAM_API_BASE || DEFAULT_API_BASE).replace(/\/+$/, '');
}

export class TelegramApi {
  constructor(token, { base = apiBase(), timeoutMs = 20_000, fetchImpl = globalThis.fetch } = {}) {
    if (!token) throw new Error('توکن ربات خالی است');
    this.token = token;
    this.base = base;
    this.timeoutMs = timeoutMs;
    this.fetch = fetchImpl;
  }

  get maskedToken() {
    if (this.token.length <= 10) return '***';
    return `${this.token.slice(0, 6)}…${this.token.slice(-3)}`;
  }

  async call(method, params = {}, { timeoutMs } = {}) {
    const url = `${this.base}/bot${this.token}/${method}`;
    let response;
    try {
      response = await this.fetch(url, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(params),
        signal: AbortSignal.timeout(timeoutMs ?? this.timeoutMs),
      });
    } catch (error) {
      const causeCode = error?.cause?.code || error?.code || '';
      let reason;
      if (error?.name === 'TimeoutError') {
        reason = 'پاسخ تلگرام دیر رسید (timeout)';
      } else if (error?.name === 'TypeError' || /fetch failed/i.test(error?.message || '')) {
        reason = `اتصال به تلگرام برقرار نشد${causeCode ? ` (${causeCode})` : ''}`;
      } else {
        reason = error?.message || 'خطای شبکه';
      }
      const wrapped = new TelegramError(method, reason);
      wrapped.cause = error;
      wrapped.network = true;
      throw wrapped;
    }

    let payload;
    try {
      payload = await response.json();
    } catch {
      throw new TelegramError(method, `پاسخ غیر JSON با کد ${response.status}`, response.status);
    }

    if (!payload?.ok) {
      const code = payload?.error_code ?? response.status;
      let description = payload?.description || `خطای ناشناخته (${response.status})`;
      if (code === 401) description = 'توکن ربات نامعتبر است';
      if (code === 403) description = 'ربات اجازهٔ این کار را ندارد یا کاربر آن را بلاک کرده است';
      if (code === 409) description = 'تعارض: یک نمونهٔ دیگر از این ربات در حال گرفتن پیام‌هاست (polling/webhook)';
      if (code === 429) description = 'محدودیت نرخ تلگرام؛ کمی بعد دوباره تلاش کنید';
      if (code === 400 && /chat not found/i.test(description)) {
        description = 'گروه پیدا نشد — ربات را در گروه عضو و GROUP_CHAT_ID را بررسی کنید';
      }
      throw new TelegramError(method, description, code);
    }
    return payload.result;
  }

  getMe(opts) {
    return this.call('getMe', {}, opts);
  }

  getWebhookInfo(opts) {
    return this.call('getWebhookInfo', {}, opts);
  }

  setWebhook(url, extra = {}, opts) {
    return this.call('setWebhook', { url, allowed_updates: ['message'], ...extra }, opts);
  }

  deleteWebhook(opts) {
    return this.call('deleteWebhook', { drop_pending_updates: false }, opts);
  }

  getChat(chatId, opts) {
    return this.call('getChat', { chat_id: chatId }, opts);
  }

  getChatMember(chatId, userId, opts) {
    return this.call('getChatMember', { chat_id: chatId, user_id: userId }, opts);
  }

  getUpdates(params = {}, opts) {
    return this.call('getUpdates', params, opts);
  }

  setMyCommands(commands, opts) {
    return this.call('setMyCommands', { commands }, opts);
  }

  sendMessage(chatId, text, extra = {}, opts) {
    return this.call('sendMessage', { chat_id: chatId, text, ...extra }, opts);
  }
}

/** پیام بلند را به تکه‌های مجاز تلگرام می‌شکند (روی مرز خط یا فاصله) */
export function splitMessage(text, limit = 3800) {
  const source = String(text ?? '');
  if (source.length <= limit) return [source];
  const chunks = [];
  let rest = source;
  while (rest.length > limit) {
    let cut = rest.lastIndexOf('\n', limit);
    if (cut < limit * 0.5) cut = rest.lastIndexOf(' ', limit);
    if (cut < limit * 0.5) cut = limit;
    chunks.push(rest.slice(0, cut).trimEnd());
    rest = rest.slice(cut).trimStart();
  }
  if (rest) chunks.push(rest);
  return chunks;
}
