import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { normalizeBot, loadTeam, loadEnvFile } from '../src/config.js';
import { tempDir, writeTeamConfig, TWO_BOTS } from './helpers/team.js';

test('normalizeBot توکن را از متغیر محیطی می‌خواند و نام‌های مستعار را نرمال می‌کند', () => {
  const bot = normalizeBot(
    { id: 'graphics', title: 'قلم', aliases: ['Design', ' GRAPHICS '], tokenEnv: 'BOT_GRAPHICS_TOKEN' },
    { BOT_GRAPHICS_TOKEN: ' 123:abc ' },
  );
  assert.equal(bot.id, 'graphics');
  assert.deepEqual(bot.aliases, ['design', 'graphics']);
  assert.equal(bot.token, '123:abc');
  assert.equal(bot.hasToken, true);
});

test('normalizeBot شناسهٔ نامعتبر و relayUrl بدون پروتکل را رد می‌کند', () => {
  assert.throws(() => normalizeBot({ id: 'Design Bot' }, {}), /شناسهٔ ربات نامعتبر/);
  assert.throws(() => normalizeBot({ id: 'design', relayUrl: 'ftp://x' }, {}), /relayUrl/);
});

test('normalizeBot بدون توکن هم ساخته می‌شود ولی hasToken=false است', () => {
  const bot = normalizeBot({ id: 'qa' }, {});
  assert.equal(bot.tokenEnv, 'BOT_QA_TOKEN');
  assert.equal(bot.hasToken, false);
  assert.deepEqual(bot.aliases, ['qa']);
});

test('loadTeam محیط را بر فایل اولویت می‌دهد و مدیرها را می‌خواند', () => {
  const dir = tempDir();
  const file = writeTeamConfig(dir, TWO_BOTS, { groupChatId: '-100999', adminUserIds: [1] });
  const team = loadTeam({
    file,
    env: {
      GROUP_CHAT_ID: '-100123',
      ADMIN_USER_IDS: '5, 6,بد',
      BOT_GRAPHICS_TOKEN: 'g',
      BOT_ANIMATION_TOKEN: 'a',
    },
    autoCreate: false,
  });
  assert.equal(team.groupChatId, '-100123');
  assert.deepEqual(team.adminUserIds, [5, 6]);
  assert.equal(team.bots.length, 3);
  assert.equal(team.byId.get('graphics').token, 'g');
});

test('loadTeam نام مستعار تکراری را تشخیص می‌دهد', () => {
  const dir = tempDir();
  const file = writeTeamConfig(dir, [
    { id: 'alpha', aliases: ['art'] },
    { id: 'beta', aliases: ['art'] },
  ]);
  assert.throws(() => loadTeam({ file, env: {}, autoCreate: false }), /نام‌مستعار/);
});

test('loadTeam در نبود فایل، نمونه را کپی می‌کند', () => {
  const dir = tempDir();
  const file = path.join(dir, 'bots.json');
  const team = loadTeam({ file, env: {} });
  assert.ok(fs.existsSync(file));
  assert.ok(team.bots.length >= 6);
});

test('loadEnvFile مقادیر را بدون بازنویسی محیط می‌خواند', () => {
  const dir = tempDir();
  const file = path.join(dir, '.env');
  fs.writeFileSync(file, '# comment\nFOO_TEST=bar\nEXISTING_TEST="keep"\n');
  const original = process.env.EXISTING_TEST;
  process.env.EXISTING_TEST = 'from-env';
  try {
    loadEnvFile(file);
    assert.equal(process.env.FOO_TEST, 'bar');
    assert.equal(process.env.EXISTING_TEST, 'from-env');
  } finally {
    delete process.env.FOO_TEST;
    if (original === undefined) delete process.env.EXISTING_TEST;
    else process.env.EXISTING_TEST = original;
  }
});
