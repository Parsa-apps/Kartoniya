const state = {
  bots: [],
  logs: [],
  groupChatId: '',
  conductorReady: false,
  timer: null,
  busy: false,
};

const el = (id) => document.getElementById(id);

const HEALTH_LABELS = {
  ok: { text: 'آنلاین', cls: 'ok' },
  no_token: { text: 'بدون توکن', cls: 'warn' },
  error: { text: 'خطا', cls: 'err' },
  unknown: { text: 'نامشخص', cls: '' },
};

function toast(message, kind = 'ok') {
  const box = document.createElement('div');
  box.className = `toast ${kind}`;
  box.textContent = message;
  el('toasts').append(box);
  setTimeout(() => box.remove(), 4200);
}

async function api(path, { method = 'GET', body } = {}) {
  const response = await fetch(path, {
    method,
    headers: body ? { 'content-type': 'application/json' } : undefined,
    body: body ? JSON.stringify(body) : undefined,
    credentials: 'same-origin',
  });
  let payload = {};
  try {
    payload = await response.json();
  } catch {
    /* پاسخ غیر JSON */
  }
  if (response.status === 401 && payload.authRequired) {
    showLogin();
    throw new Error('نشست منقضی شد؛ دوباره وارد شوید');
  }
  if (!response.ok || payload.ok === false) {
    throw new Error(payload.error || `خطای ${response.status}`);
  }
  return payload;
}

function showLogin() {
  el('login-view').classList.remove('hidden');
  el('app-view').classList.add('hidden');
  if (state.timer) {
    clearInterval(state.timer);
    state.timer = null;
  }
  el('password')?.focus();
}

function showApp() {
  el('login-view').classList.add('hidden');
  el('app-view').classList.remove('hidden');
}

function faTime(iso) {
  try {
    return new Date(iso).toLocaleTimeString('fa-IR', { hour: '2-digit', minute: '2-digit', second: '2-digit' });
  } catch {
    return '';
  }
}

function healthBadge(health) {
  const key = health?.ok ? 'ok' : health?.status || 'unknown';
  const info = HEALTH_LABELS[key] || HEALTH_LABELS.unknown;
  return { text: info.text, cls: info.cls, title: health?.message || '' };
}

function renderSummary() {
  const online = state.bots.filter((bot) => bot.health?.ok).length;
  const off = state.bots.filter((bot) => !bot.enabled).length;
  const noToken = state.bots.filter((bot) => !bot.hasToken).length;
  el('stat-online').textContent = String(online);
  el('stat-off').textContent = String(off);
  el('stat-notoken').textContent = String(noToken);
  el('stat-group').textContent = state.groupChatId || 'تنظیم نشده';
  el('setup-banner').classList.toggle('hidden', noToken < state.bots.length);
  el('subtitle').textContent = `${state.bots.length} ربات تخصصی · ${
    state.conductorReady ? 'هماهنگ‌کننده آماده' : 'توکن هماهنگ‌کننده تنظیم نشده'
  }`;
  if (el('group-id').value !== (state.groupChatId || '')) el('group-id').value = state.groupChatId || '';
}

function renderBots() {
  const host = el('bots');
  host.textContent = '';
  const template = el('bot-card-template');

  for (const bot of state.bots) {
    const node = template.content.firstElementChild.cloneNode(true);
    node.dataset.id = bot.id;
    node.classList.toggle('is-off', !bot.enabled);
    node.querySelector('[data-field="emoji"]').textContent = bot.emoji;
    node.querySelector('[data-field="title"]').textContent = bot.title;
    node.querySelector('[data-field="role"]').textContent = bot.role;
    node.querySelector('[data-field="username"]').textContent = bot.health?.username || (bot.hasToken ? '' : '—');

    const badge = node.querySelector('[data-field="health"]');
    const info = healthBadge(bot.health);
    badge.textContent = info.text;
    badge.className = `badge ${info.cls}`;
    badge.title = info.title;
    if (!bot.enabled) badge.textContent = 'خاموش';

    const switchBtn = node.querySelector('[data-field="switch"]');
    switchBtn.setAttribute('aria-checked', String(Boolean(bot.enabled)));
    switchBtn.title = bot.enabled ? 'خاموش کردن' : 'روشن کردن';
    switchBtn.addEventListener('click', () => toggleBot(bot.id, !bot.enabled, switchBtn));

    node.querySelector('[data-field="sent"]').textContent = String(bot.stats?.sent ?? 0);
    node.querySelector('[data-field="routed"]').textContent = String(bot.stats?.routed ?? 0);
    node.querySelector('[data-field="errors"]').textContent = String(bot.stats?.errors ?? 0);

    const note = node.querySelector('[data-field="note"]');
    if (!bot.hasToken) note.textContent = `توکن تنظیم نشده: ${bot.tokenEnv}`;
    else if (bot.health?.webhookUrl) note.textContent = 'webhook فعال است';
    else if (bot.health?.ok) note.textContent = 'آمادهٔ دریافت دستور در گروه';
    else note.textContent = bot.health?.message || '';

    node.querySelector('[data-action="health"]').addEventListener('click', (event) => checkHealth(bot.id, event.currentTarget));
    node.querySelector('[data-action="test"]').addEventListener('click', (event) => sendTest(bot.id, event.currentTarget));
    node.querySelector('[data-action="commands"]').addEventListener('click', () => setCommands(bot.id));
    host.append(node);
  }
}

function renderLogs() {
  const host = el('logs');
  host.textContent = '';
  if (!state.logs.length) {
    const li = document.createElement('li');
    li.className = 'empty';
    li.textContent = 'هنوز رویدادی ثبت نشده است.';
    host.append(li);
    return;
  }
  for (const entry of state.logs) {
    const li = document.createElement('li');
    li.className = entry.level || 'info';
    const time = document.createElement('time');
    time.textContent = faTime(entry.at);
    const who = document.createElement('span');
    who.className = 'who';
    const bot = state.bots.find((b) => b.id === entry.botId);
    who.textContent = bot ? `${bot.emoji} ${bot.title}` : 'سیستم';
    const text = document.createElement('span');
    text.textContent = entry.text;
    li.append(time, who, text);
    host.append(li);
  }
}

function render() {
  renderSummary();
  renderBots();
  renderLogs();
}

async function loadState({ silent = false } = {}) {
  try {
    const data = await api('/api/state');
    state.bots = data.bots || [];
    state.logs = data.logs || [];
    state.groupChatId = data.groupChatId || '';
    state.conductorReady = Boolean(data.conductorReady);
    render();
    const chip = el('live-chip');
    chip.textContent = `به‌روزرسانی ${new Date().toLocaleTimeString('fa-IR', { hour: '2-digit', minute: '2-digit' })}`;
    chip.classList.remove('offline');
    if (!silent) showApp();
  } catch (error) {
    const chip = el('live-chip');
    chip.textContent = 'قطع ارتباط';
    chip.classList.add('offline');
    if (!silent) toast(error.message, 'error');
  }
}

async function withBusy(button, fn) {
  if (state.busy) return;
  state.busy = true;
  const original = button?.textContent;
  if (button) {
    button.disabled = true;
    button.textContent = '…';
  }
  try {
    await fn();
  } finally {
    state.busy = false;
    if (button) {
      button.disabled = false;
      button.textContent = original;
    }
  }
}

async function toggleBot(id, active, button) {
  button.disabled = true;
  try {
    const result = await api(`/api/bots/${id}/active`, { method: 'POST', body: { active } });
    const notes = (result.notes || []).join(' · ');
    toast(active ? `روشن شد${notes ? ` — ${notes}` : ''}` : `خاموش شد${notes ? ` — ${notes}` : ''}`, 'ok');
    await loadState({ silent: true });
  } catch (error) {
    toast(error.message, 'error');
    button.disabled = false;
  }
}

async function checkHealth(id, button) {
  await withBusy(button, async () => {
    try {
      const result = await api(`/api/bots/${id}/health`, { method: 'POST' });
      toast(result.health.ok ? `آنلاین: ${result.health.username || ''}` : `مشکل: ${result.health.message}`, result.health.ok ? 'ok' : 'error');
      await loadState({ silent: true });
    } catch (error) {
      toast(error.message, 'error');
    }
  });
}

async function sendTest(id, button) {
  await withBusy(button, async () => {
    try {
      await api(`/api/bots/${id}/test`, { method: 'POST', body: {} });
      toast('پیام آزمایشی به گروه ارسال شد', 'ok');
      await loadState({ silent: true });
    } catch (error) {
      toast(error.message, 'error');
    }
  });
}

async function setCommands(id) {
  const input = prompt('دستورهای منوی ربات را با کاما جدا کنید (بدون اسلش):\nمثال: start, help, status, report');
  if (!input) return;
  const commands = input
    .split(/[,،\n]+/)
    .map((item) => item.trim())
    .filter(Boolean)
    .map((command) => ({ command, description: 'دستور تیم پارسا اپس' }));
  try {
    await api(`/api/bots/${id}/commands`, { method: 'POST', body: { commands } });
    toast('منوی دستورهای ربات ثبت شد', 'ok');
    await loadState({ silent: true });
  } catch (error) {
    toast(error.message, 'error');
  }
}

async function broadcast() {
  const text = el('broadcast-text').value.trim();
  if (!text) {
    toast('متن اطلاعیه خالی است', 'error');
    return;
  }
  await withBusy(el('broadcast-btn'), async () => {
    try {
      await api('/api/broadcast', { method: 'POST', body: { text } });
      el('broadcast-text').value = '';
      toast('اطلاعیه در گروه ارسال شد', 'ok');
      await loadState({ silent: true });
    } catch (error) {
      toast(error.message, 'error');
    }
  });
}

async function saveGroupId() {
  const groupChatId = el('group-id').value.trim();
  await withBusy(el('save-group-btn'), async () => {
    try {
      const result = await api('/api/settings', { method: 'POST', body: { groupChatId } });
      state.groupChatId = result.groupChatId || '';
      toast('شناسهٔ گروه ذخیره شد', 'ok');
      await loadState({ silent: true });
    } catch (error) {
      toast(error.message, 'error');
    }
  });
}

async function login(event) {
  event.preventDefault();
  const password = el('password').value;
  const errorBox = el('login-error');
  errorBox.textContent = '';
  try {
    await api('/api/login', { method: 'POST', body: { password } });
    el('password').value = '';
    await loadState();
    startAutoRefresh();
  } catch (error) {
    errorBox.textContent = error.message;
  }
}

async function logout() {
  try {
    await api('/api/logout', { method: 'POST' });
  } catch {
    /* بی‌اهمیت */
  }
  showLogin();
}

function startAutoRefresh() {
  if (state.timer) clearInterval(state.timer);
  state.timer = setInterval(() => {
    if (!document.hidden) loadState({ silent: true });
  }, 20_000);
}

async function init() {
  el('login-form').addEventListener('submit', login);
  el('logout-btn').addEventListener('click', logout);
  el('refresh-btn').addEventListener('click', () => loadState());
  el('logs-refresh').addEventListener('click', () => loadState({ silent: true }));
  el('broadcast-btn').addEventListener('click', broadcast);
  el('save-group-btn').addEventListener('click', saveGroupId);

  try {
    const session = await api('/api/session');
    if (session.authed) {
      await loadState();
      startAutoRefresh();
    } else {
      showLogin();
    }
  } catch {
    showLogin();
  }
}

init();
