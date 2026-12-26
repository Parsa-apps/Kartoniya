import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { Conductor, parseCommand, resolveRoute, MANAGEMENT_COMMANDS } from '../src/conductor.js';
import { startFakeTelegram } from './helpers/fake-telegram.js';
import { tempDir, buildRig, TWO_BOTS } from './helpers/team.js';

const TOKENS = {
  conductor: 'c:CONDUCTOR',
  graphics: 'g:GRAPHICS',
  animation: 'a:ANIMATION',
  developer: 'd:DEVELOPER',
};

const BOTS = [
  { ...TWO_BOTS[0], tokenEnv: 'BOT_GRAPHICS_TOKEN' },
  { ...TWO_BOTS[1], tokenEnv: 'BOT_ANIMATION_TOKEN' },
  { ...TWO_BOTS[2], tokenEnv: 'BOT_DEVELOPER_TOKEN' },
];

const CHAT_ID = -1001234;

function makeUpdate(text, { userId = 7, chatId = CHAT_ID, id = 1, isBot = false } = {}) {
  return {
    update_id: id,
    message: {
      message_id: id,
      date: 0,
      text,
      chat: { id: chatId, type: 'supergroup' },
      from: { id: userId, is_bot: isBot, first_name: 'پارسا', username: 'parsa_admin' },
    },
  };
}

async function setup({ relayUrl = '' } = {}) {
  const fake = await startFakeTelegram({
    bots: {
      [TOKENS.conductor]: { username: 'parsa_ops_bot', id: 11 },
      [TOKENS.graphics]: { username: 'parsa_design_bot', id: 12 },
      [TOKENS.animation]: { username: 'parsa_anim_bot', id: 13 },
      [TOKENS.developer]: { username: 'parsa_dev_bot', id: 14 },
    },
  });
  const dir = tempDir();
  const bots = BOTS.map((bot) => ({ ...bot, ...(bot.id === 'graphics' && relayUrl ? { relayUrl } : {}) }));
  const env = {
    CONDUCTOR_TOKEN: TOKENS.conductor,
    BOT_GRAPHICS_TOKEN: TOKENS.graphics,
    BOT_ANIMATION_TOKEN: TOKENS.animation,
    BOT_DEVELOPER_TOKEN: TOKENS.developer,
    GROUP_CHAT_ID: String(CHAT_ID),
    ADMIN_USER_IDS: '7',
    TELEGRAM_API_BASE: fake.url,
  };
  const rig = buildRig({ dir, bots, extra: { groupChatId: String(CHAT_ID) }, env });
  const conductor = new Conductor({ team: rig.team, store: rig.store, service: rig.service });

  return { fake, conductor, ...rig, apiBase: fake.url };
}

test('parseCommand دستور و مقصد را جدا می‌کند', () => {
  assert.deepEqual(parseCommand('/ask@ParsaOpsBot dev یک دکمه'), {
    command: 'ask',
    addressedTo: 'parsaopsbot',
    rest: 'dev یک دکمه',
    raw: '/ask@ParsaOpsBot dev یک دکمه',
  });
  assert.equal(parseCommand('سلام'), null);
  assert.equal(parseCommand('/'), null);
  assert.ok(MANAGEMENT_COMMANDS.has(parseCommand('/bots').command));
});

test('resolveRoute نقش را از دستور، پیشوند و متن فارسی می‌شناسد', () => {
  const team = { bots: BOTS };
  const byCommand = resolveRoute('/design یک لوگوی گرد', team);
  assert.equal(byCommand.bot.id, 'graphics');
  assert.equal(byCommand.task, 'یک لوگوی گرد');

  const byPrefix = resolveRoute('گرافیک: لوگوی گرد', team);
  assert.equal(byPrefix.bot.id, 'graphics');
  assert.equal(byPrefix.task, 'لوگوی گرد');

  assert.equal(resolveRoute('/bots', team), null);
  assert.equal(resolveRoute('یک پیام عادی', team), null);
});

test('/bots فهرست تیم را با هویت هماهنگ‌کننده می‌فرستد', async () => {
  const rig = await setup();
  try {
    await rig.conductor.handleUpdate(makeUpdate('/bots'));
    const sent = rig.fake.callsOf('sendMessage');
    assert.equal(sent.length, 1);
    assert.equal(sent[0].token, TOKENS.conductor);
    assert.match(sent[0].payload.text, /تیم پارسا اپس/);
    assert.match(sent[0].payload.text, /قلم/);
  } finally {
    await rig.fake.close();
  }
});

test('/off ربات را خاموش می‌کند و مسیردهی بعدی رد می‌شود', async () => {
  const rig = await setup();
  try {
    await rig.conductor.handleUpdate(makeUpdate('/off anim', { id: 1 }));
    assert.equal(rig.store.bot('animation').enabled, false);

    rig.fake.clear();
    await rig.conductor.handleUpdate(makeUpdate('/anim یک تیزر بساز', { id: 2 }));
    const sent = rig.fake.callsOf('sendMessage');
    assert.equal(sent.length, 1);
    assert.equal(sent[0].token, TOKENS.conductor);
    assert.match(sent[0].payload.text, /خاموش است/);
  } finally {
    await rig.fake.close();
  }
});

test('کاربر غیرمجاز نمی‌تواند دستور مدیریتی بدهد', async () => {
  const rig = await setup();
  try {
    await rig.conductor.handleUpdate(makeUpdate('/off anim', { userId: 99 }));
    assert.equal(rig.store.bot('animation').enabled, true);
    assert.match(rig.fake.callsOf('sendMessage').at(-1).payload.text, /⛔️/);
  } finally {
    await rig.fake.close();
  }
});

test('/dev درخواست را با هویت ربات برنامه‌نویس می‌فرستد و آمار را بالا می‌برد', async () => {
  const rig = await setup();
  try {
    await rig.conductor.handleUpdate(makeUpdate('/dev دکمهٔ خرید را بساز', { id: 5 }));
    const byDev = rig.fake.callsOf('sendMessage').filter((call) => call.token === TOKENS.developer);
    assert.equal(byDev.length, 1);
    assert.match(byDev[0].payload.text, /برنامه‌نویس/);
    assert.match(byDev[0].payload.text, /دکمهٔ خرید را بساز/);
    assert.equal(byDev[0].payload.chat_id, CHAT_ID);
    assert.equal(rig.store.bot('developer').stats.routed, 1);
    assert.equal(rig.store.bot('developer').stats.sent, 1);
  } finally {
    await rig.fake.close();
  }
});

test('درخواست با پیشوند فارسی مسیردهی می‌شود', async () => {
  const rig = await setup();
  try {
    await rig.conductor.handleUpdate(makeUpdate('گرافیک: پوستر جشن', { id: 6 }));
    const byGraphics = rig.fake.callsOf('sendMessage').filter((call) => call.token === TOKENS.graphics);
    assert.equal(byGraphics.length, 1);
    assert.match(byGraphics[0].payload.text, /پوستر جشن/);
  } finally {
    await rig.fake.close();
  }
});

test('ربات دارای relayUrl درخواست را به سرویس بیرونی می‌فرستد', async () => {
  const received = [];
  const relay = http.createServer((req, res) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      received.push(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      res.writeHead(200, { 'content-type': 'application/json' }).end('{"ok":true}');
    });
  });
  await new Promise((resolve) => relay.listen(0, '127.0.0.1', resolve));
  const relayUrl = `http://127.0.0.1:${relay.address().port}/hook`;

  const rig = await setup({ relayUrl });
  try {
    await rig.conductor.handleUpdate(makeUpdate('/design بنر فروشگاه', { id: 8 }));
    assert.equal(received.length, 1);
    assert.equal(received[0].botId, 'graphics');
    assert.equal(received[0].task, 'بنر فروشگاه');
    assert.equal(received[0].chatId, CHAT_ID);
    const byGraphics = rig.fake.callsOf('sendMessage').filter((call) => call.token === TOKENS.graphics);
    assert.equal(byGraphics.length, 0);
    assert.equal(rig.store.bot('graphics').stats.routed, 1);
  } finally {
    await rig.fake.close();
    await new Promise((resolve) => relay.close(resolve));
  }
});

test('پیام ربات‌ها نادیده گرفته می‌شود و /id شناسهٔ گروه را می‌گوید', async () => {
  const rig = await setup();
  try {
    await rig.conductor.handleUpdate(makeUpdate('/design حلقه', { isBot: true }));
    assert.equal(rig.fake.callsOf('sendMessage').length, 0);

    await rig.conductor.handleUpdate(makeUpdate('/id', { id: 9 }));
    assert.match(rig.fake.callsOf('sendMessage').at(-1).payload.text, new RegExp(String(CHAT_ID)));
  } finally {
    await rig.fake.close();
  }
});

test('درخواست بدون توکن، پیام خطای گویا می‌دهد', async () => {
  const rig = await setup();
  try {
    rig.team.byId.get('developer').hasToken = false;
    rig.team.byId.get('developer').token = '';
    await rig.conductor.handleUpdate(makeUpdate('/dev تست', { id: 10 }));
    assert.match(rig.fake.callsOf('sendMessage').at(-1).payload.text, /توکن/);
  } finally {
    await rig.fake.close();
  }
});
