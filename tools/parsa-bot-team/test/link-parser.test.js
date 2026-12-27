import test from 'node:test';
import assert from 'node:assert/strict';
import { parseShareLink, buildXrayConfig, describe } from '../src/link-parser.js';

const REALITY = 'vless://11111111-2222-3333-4444-555555555555@example.com:443?type=tcp&security=reality&sni=cdn.example.com&fp=chrome&pbk=PUBKEY123&sid=abcd&flow=xtls-rprx-vision#Parsa';

const WS = 'vless://11111111-2222-3333-4444-555555555555@ws.example.com:8443?type=ws&security=tls&sni=ws.example.com&path=%2Fvless&host=ws.example.com&alpn=h2,http/1.1';

test('لینک Reality درست پارس می‌شود', () => {
  const parsed = parseShareLink(REALITY);
  assert.equal(parsed.address, 'example.com');
  assert.equal(parsed.port, 443);
  assert.equal(parsed.type, 'tcp');
  assert.equal(parsed.security, 'reality');
  assert.equal(parsed.pbk, 'PUBKEY123');
  assert.equal(parsed.sid, 'abcd');
  assert.equal(parsed.flow, 'xtls-rprx-vision');
  assert.equal(parsed.sni, 'cdn.example.com');
});

test('کانفیگ Reality شامل inbound های http و socks است', () => {
  const config = buildXrayConfig(parseShareLink(REALITY), { httpPort: 18009, socksPort: 18008 });
  const http = config.inbounds.find((i) => i.protocol === 'http');
  const socks = config.inbounds.find((i) => i.protocol === 'socks');
  assert.equal(http.port, 18009);
  assert.equal(http.listen, '127.0.0.1');
  assert.equal(socks.port, 18008);

  const out = config.outbounds.find((o) => o.protocol === 'vless');
  assert.equal(out.settings.vnext[0].address, 'example.com');
  assert.equal(out.settings.vnext[0].port, 443);
  assert.equal(out.settings.vnext[0].users[0].flow, 'xtls-rprx-vision');
  assert.equal(out.streamSettings.security, 'reality');
  assert.equal(out.streamSettings.realitySettings.publicKey, 'PUBKEY123');
  assert.equal(out.streamSettings.realitySettings.shortId, 'abcd');
});

test('لینک WebSocket + TLS به wsSettings و tlsSettings تبدیل می‌شود', () => {
  const parsed = parseShareLink(WS);
  const config = buildXrayConfig(parsed);
  const out = config.outbounds.find((o) => o.protocol === 'vless');
  assert.equal(out.streamSettings.network, 'ws');
  assert.equal(out.streamSettings.security, 'tls');
  assert.equal(out.streamSettings.wsSettings.path, '/vless');
  assert.equal(out.streamSettings.wsSettings.headers.Host, 'ws.example.com');
  assert.deepEqual(out.streamSettings.tlsSettings.alpn, ['h2', 'http/1.1']);
  assert.equal(out.settings.vnext[0].users[0].flow, undefined);
});

test('لینک ناقص یا نوع نامعتبر رد می‌شود', () => {
  assert.throws(() => parseShareLink(''), /خالی/);
  assert.throws(() => parseShareLink('ss://abc@host:443'), /پشتیبانی نمی‌شود/);
  assert.throws(
    () => parseShareLink('vless://1111@host:443?security=reality&type=tcp'),
    /pbk/,
  );
  assert.throws(() => parseShareLink('vless://1111@host:443?type=quic'), /پشتیبانی نمی‌شود/);
  assert.throws(() => parseShareLink('vless://@host:443'), /UUID/);
});

test('describe شناسه را کامل لو نمی‌دهد', () => {
  const text = describe(parseShareLink(REALITY));
  assert.match(text, /example\.com:443/);
  assert.ok(!text.includes('11111111-2222-3333-4444-555555555555'));
});
