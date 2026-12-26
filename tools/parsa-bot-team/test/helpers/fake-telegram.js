import http from 'node:http';

/**
 * سرور جعلی Bot API برای تست‌های بدون شبکه.
 * هر ربات با توکن و نام‌کاربری معرفی می‌شود؛ همهٔ فراخوانی‌ها ثبت می‌شوند.
 */
export async function startFakeTelegram({ bots = {}, failWith = null } = {}) {
  const calls = [];
  const updates = [];
  let webhookUrls = {};
  let messageId = 1000;

  const byToken = new Map(
    Object.entries(bots).map(([token, config]) => [token, { id: config.id ?? 1000 + Math.floor(Math.random() * 999), ...config }]),
  );

  const server = http.createServer((req, res) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8');
      let payload = {};
      try {
        payload = raw ? JSON.parse(raw) : {};
      } catch {
        payload = {};
      }
      const match = (req.url || '').match(/^\/bot([^/]+)\/([A-Za-z]+)$/);
      if (!match) {
        res.writeHead(404, { 'content-type': 'application/json' }).end(JSON.stringify({ ok: false, error_code: 404 }));
        return;
      }
      const [, token, method] = match;
      calls.push({ token, method, payload });
      const bot = byToken.get(token);

      const send = (body, status = 200) => {
        res.writeHead(status, { 'content-type': 'application/json' }).end(JSON.stringify(body));
      };

      if (!bot) {
        send({ ok: false, error_code: 401, description: 'Unauthorized' });
        return;
      }
      if (failWith && failWith.method === method) {
        send({ ok: false, error_code: failWith.code ?? 400, description: failWith.description ?? 'Bad Request' });
        return;
      }

      switch (method) {
        case 'getMe':
          send({ ok: true, result: { id: bot.id, is_bot: true, first_name: bot.name || bot.username, username: bot.username } });
          return;
        case 'getWebhookInfo':
          send({ ok: true, result: { url: webhookUrls[token] || '', pending_update_count: 0 } });
          return;
        case 'setWebhook':
          webhookUrls[token] = payload.url;
          send({ ok: true, result: true });
          return;
        case 'deleteWebhook':
          webhookUrls[token] = '';
          send({ ok: true, result: true });
          return;
        case 'sendMessage':
          messageId += 1;
          send({
            ok: true,
            result: {
              message_id: messageId,
              chat: { id: payload.chat_id },
              text: payload.text,
              from: { username: bot.username },
            },
          });
          return;
        case 'getUpdates': {
          const batch = updates.splice(0, updates.length);
          send({ ok: true, result: batch });
          return;
        }
        case 'setMyCommands':
          send({ ok: true, result: true });
          return;
        case 'getChat':
          send({ ok: true, result: { id: payload.chat_id, type: 'supergroup', title: 'Parsa Apps' } });
          return;
        default:
          send({ ok: false, error_code: 400, description: `Unknown method ${method}` });
      }
    });
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();

  return {
    url: `http://127.0.0.1:${port}`,
    calls,
    callsOf(method) {
      return calls.filter((call) => call.method === method);
    },
    setWebhookFor(token, url) {
      webhookUrls[token] = url;
    },
    pushUpdate(update) {
      updates.push(update);
    },
    clear() {
      calls.length = 0;
    },
    close() {
      return new Promise((resolve) => server.close(resolve));
    },
  };
}
