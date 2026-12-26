import test from 'node:test';
import assert from 'node:assert/strict';
import { createDashboardServer, createSession, verifySession, parseCookies } from '../src/dashboard.js';
import { startFakeTelegram } from './helpers/fake-telegram.js';
import { tempDir, buildRig, TWO_BOTS } from './helpers/team.js';

const TOKENS = {
  conductor: 'c:CONDUCTOR',
  graphics: 'g:GRAPHICS',
  animation: 'a:ANIMATION',
};

const CHAT_ID = -1009876;

async function setup({ password = 'رمز-تست' } = {}) {
  const fake = await startFakeTelegram({
    bots: {
      [TOKENS.conductor]: { username: 'parsa_ops_bot' },
      [TOKENS.graphics]: { username: 'parsa_design_bot' },
      [TOKENS.animation]: { username: 'parsa_anim_bot' },
    },
  });
  const dir = tempDir();
  const env = {
    CONDUCTOR_TOKEN: TOKENS.conductor,
    BOT_GRAPHICS_TOKEN: TOKENS.graphics,
    BOT_ANIMATION_TOKEN: TOKENS.animation,
    GROUP_CHAT_ID: String(CHAT_ID),
    TELEGRAM_API_BASE: fake.url,
    DASHBOARD_PASSWORD: password,
  };
  const rig = buildRig({ dir, bots: TWO_BOTS.slice(0, 2), extra: { groupChatId: String(CHAT_ID) }, env });

  process.env.DATA_DIR = dir;
  process.env.SESSION_SECRET = 'test-secret';
  const server = createDashboardServer({ team: rig.team, store: rig.store, service: rig.service, env });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  return { fake, server, base, rig, password, close: async () => {
    await new Promise((resolve) => server.close(resolve));
    await fake.close();
  } };
}

test('کوکی نشست امضا می‌شود و قابل جعل نیست', () => {
  const token = createSession('secret', 1_000_000);
  assert.equal(verifySession(token, 'secret', 1_000_000), true);
  assert.equal(verifySession(token, 'other', 1_000_000), false);
  assert.equal(verifySession(token, 'secret', 1_000_000 + 13 * 60 * 60 * 1000), false);
  assert.equal(verifySession('v1.1.deadbeef', 'secret', 1_000_000), false);
  assert.deepEqual(parseCookies('a=1; b=2'), { a: '1', b: '2' });
});

test('داشبورد بدون ورود، API را قفل می‌کند', async () => {
  const ctx = await setup();
  try {
    const state = await fetch(`${ctx.base}/api/state`);
    assert.equal(state.status, 401);

    const wrong = await fetch(`${ctx.base}/api/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ password: 'غلط' }),
    });
    assert.equal(wrong.status, 401);

    const page = await fetch(`${ctx.base}/`);
    assert.equal(page.status, 200);
    assert.match(await page.text(), /تیم ربات‌های پارسا اپس/);
  } finally {
    await ctx.close();
  }
});

test('ورود درست کوکی می‌دهد و وضعیت ربات‌ها را برمی‌گرداند', async () => {
  const ctx = await setup();
  try {
    const login = await fetch(`${ctx.base}/api/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ password: ctx.password }),
    });
    assert.equal(login.status, 200);
    const cookie = login.headers.getSetCookie().map((c) => c.split(';')[0]).join('; ');
    assert.match(cookie, /pt_session=v1\./);

    const state = await fetch(`${ctx.base}/api/state`, { headers: { cookie } });
    assert.equal(state.status, 200);
    const data = await state.json();
    assert.equal(data.ok, true);
    assert.equal(data.groupChatId, String(CHAT_ID));
    assert.equal(data.bots.length, 2);
    assert.equal(data.conductorReady, true);
    const graphics = data.bots.find((b) => b.id === 'graphics');
    assert.equal(graphics.health.ok, true);
    assert.equal(graphics.health.username, '@parsa_design_bot');

    const root = await fetch(`${ctx.base}/`, { headers: { cookie } });
    assert.equal(root.status, 200);
  } finally {
    await ctx.close();
  }
});

test('خاموش کردن ربات از داشبورد، خاموشی را ذخیره می‌کند', async () => {
  const ctx = await setup();
  try {
    const login = await fetch(`${ctx.base}/api/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ password: ctx.password }),
    });
    const cookie = login.headers.getSetCookie().map((c) => c.split(';')[0]).join('; ');

    const off = await fetch(`${ctx.base}/api/bots/graphics/active`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', cookie },
      body: JSON.stringify({ active: false }),
    });
    const offData = await off.json();
    assert.equal(offData.ok, true);
    assert.equal(ctx.rig.store.bot('graphics').enabled, false);

    const state = await fetch(`${ctx.base}/api/state`, { headers: { cookie } });
    const data = await state.json();
    assert.equal(data.bots.find((b) => b.id === 'graphics').enabled, false);

    const on = await fetch(`${ctx.base}/api/bots/graphics/active`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', cookie },
      body: JSON.stringify({ active: true }),
    });
    assert.equal((await on.json()).ok, true);
    assert.equal(ctx.rig.store.bot('graphics').enabled, true);
  } finally {
    await ctx.close();
  }
});

test('پیام تست و اطلاعیه با توکن درست ارسال می‌شوند', async () => {
  const ctx = await setup();
  try {
    const login = await fetch(`${ctx.base}/api/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ password: ctx.password }),
    });
    const cookie = login.headers.getSetCookie().map((c) => c.split(';')[0]).join('; ');

    const test1 = await fetch(`${ctx.base}/api/bots/animation/test`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', cookie },
      body: JSON.stringify({}),
    });
    assert.equal(test1.status, 200);
    assert.equal(ctx.fake.callsOf('sendMessage').filter((c) => c.token === TOKENS.animation).length, 1);

    const broadcast = await fetch(`${ctx.base}/api/broadcast`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', cookie },
      body: JSON.stringify({ text: 'نسخهٔ تازه در راه است' }),
    });
    assert.equal(broadcast.status, 200);
    const lastConductor = ctx.fake
      .callsOf('sendMessage')
      .filter((c) => c.token === TOKENS.conductor)
      .at(-1);
    assert.equal(lastConductor.payload.text, 'نسخهٔ تازه در راه است');
  } finally {
    await ctx.close();
  }
});

test('ربات بدون توکن در داشبورد وضعیت no_token می‌گیرد', async () => {
  const ctx = await setup();
  try {
    ctx.rig.team.byId.get('animation').hasToken = false;
    ctx.rig.team.byId.get('animation').token = '';
    const health = await ctx.rig.service.health('animation', { force: true });
    assert.equal(health.ok, false);
    assert.equal(health.status, 'no_token');
    assert.match(health.message, /BOT_ANIMATION_TOKEN/);
  } finally {
    await ctx.close();
  }
});
