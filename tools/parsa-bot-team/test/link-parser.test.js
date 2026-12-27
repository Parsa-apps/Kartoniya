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
  assert.throws(() => parseShareLink('vmess://eyJhZGQiOiJ4In0='), /پشتیبانی نمی‌شود/);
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

// ── Shadowsocks ───────────────────────────────────────
const SS_B64 =
  'ss://YWVzLTI1Ni1nY206WlJwZ2FCZUd4dEVOSVhndmhwa1pCS3o5R25XUlMyZFljeDlPK2EyaXdOND0@45.159.13.18:19999#%5B26339%5D';

test('لینک ss با userinfo base64 پارس می‌شود', () => {
  const parsed = parseShareLink(SS_B64);
  assert.equal(parsed.protocol, 'shadowsocks');
  assert.equal(parsed.method, 'aes-256-gcm');
  assert.equal(parsed.address, '45.159.13.18');
  assert.equal(parsed.port, 19999);
  assert.equal(parsed.password, 'ZRpgaBeGxtENIXgvhpkZBKz9GnWRS2dYcx9O+a2iwN4=');
});

test('لینک ss با userinfo ساده و قالب قدیمی هم کار می‌کند', () => {
  const plain = parseShareLink('ss://aes-256-gcm:secret@1.2.3.4:8388#plain');
  assert.equal(plain.method, 'aes-256-gcm');
  assert.equal(plain.password, 'secret');
  assert.equal(plain.port, 8388);

  const legacy = parseShareLink(
    `ss://${Buffer.from('chacha20-ietf-poly1305:pw@5.6.7.8:443').toString('base64')}`,
  );
  assert.equal(legacy.method, 'chacha20-ietf-poly1305');
  assert.equal(legacy.address, '5.6.7.8');
  assert.equal(legacy.port, 443);
});

test('کانفیگ خروجی ss شامل inbound http و outbound shadowsocks است', () => {
  const config = buildXrayConfig(parseShareLink(SS_B64), { httpPort: 18019 });
  assert.equal(config.inbounds.find((i) => i.protocol === 'http').port, 18019);
  const out = config.outbounds.find((o) => o.protocol === 'shadowsocks');
  assert.equal(out.tag, 'ss-out');
  assert.equal(out.settings.servers[0].method, 'aes-256-gcm');
  assert.equal(out.settings.servers[0].address, '45.159.13.18');
  assert.equal(config.routing.rules[0].outboundTag, 'ss-out');
});

test('ss با plugin یا رمزنگاری ناشناخته رد می‌شود', () => {
  assert.throws(
    () => parseShareLink('ss://YWVzLTI1Ni1nY206cHc=@1.2.3.4:8388?plugin=obfs-local%3Bobfs%3Dhttp'),
    /plugin/,
  );
  assert.throws(() => parseShareLink('ss://rc4-md5:pw@1.2.3.4:8388'), /پشتیبانی نمی‌شود/);
});

test('describe برای ss رمز را نشان نمی‌دهد', () => {
  const text = describe(parseShareLink(SS_B64));
  assert.match(text, /45\.159\.13\.18:19999/);
  assert.match(text, /aes-256-gcm/);
  assert.ok(!text.includes('ZRpgaBeGxtENIXgvhpkZBKz9GnWRS2dYcx9O+a2iwN4='));
});
