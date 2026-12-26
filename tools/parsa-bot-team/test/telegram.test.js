import test from 'node:test';
import assert from 'node:assert/strict';
import { TelegramApi, TelegramError, splitMessage } from '../src/telegram.js';
import { startFakeTelegram } from './helpers/fake-telegram.js';

test('getMe و sendMessage با سرور جعلی کار می‌کنند', async () => {
  const fake = await startFakeTelegram({ bots: { '111:AAA': { username: 'parsa_dev_bot' } } });
  try {
    const api = new TelegramApi('111:AAA', { base: fake.url });
    const me = await api.getMe();
    assert.equal(me.username, 'parsa_dev_bot');

    const sent = await api.sendMessage(-100123, 'سلام تیم');
    assert.ok(sent.message_id > 0);
    const call = fake.callsOf('sendMessage').at(-1);
    assert.equal(call.payload.chat_id, -100123);
    assert.equal(call.payload.text, 'سلام تیم');
  } finally {
    await fake.close();
  }
});

test('توکن نامعتبر خطای فارسی و کد ۴۰۱ می‌دهد', async () => {
  const fake = await startFakeTelegram({ bots: { '111:AAA': { username: 'x_bot' } } });
  try {
    const api = new TelegramApi('999:WRONG', { base: fake.url });
    await assert.rejects(api.getMe(), (error) => {
      assert.ok(error instanceof TelegramError);
      assert.equal(error.code, 401);
      assert.match(error.message, /توکن ربات نامعتبر/);
      return true;
    });
  } finally {
    await fake.close();
  }
});

test('خطای ۴۰۹ و ۴۲۹ پیام گویا می‌گیرند', async () => {
  const fake = await startFakeTelegram({
    bots: { '111:AAA': { username: 'x_bot' } },
    failWith: { method: 'sendMessage', code: 429, description: 'Too Many Requests' },
  });
  try {
    const api = new TelegramApi('111:AAA', { base: fake.url });
    await assert.rejects(api.sendMessage(1, 'x'), /محدودیت نرخ/);
  } finally {
    await fake.close();
  }
});

test('splitMessage متن بلند را به تکه‌های مجاز می‌شکند', () => {
  const line = 'یک خط فارسی برای آزمایش تقسیم پیام.';
  const text = Array.from({ length: 400 }, () => line).join('\n');
  const parts = splitMessage(text, 3800);
  assert.ok(parts.length > 1);
  for (const part of parts) assert.ok(part.length <= 3800);
  assert.equal(parts.join('\n').replace(/\s+/g, ' ').trim(), text.replace(/\s+/g, ' ').trim());
});

test('splitMessage متن کوتاه را دست نمی‌زند', () => {
  assert.deepEqual(splitMessage('کوتاه', 3800), ['کوتاه']);
});
