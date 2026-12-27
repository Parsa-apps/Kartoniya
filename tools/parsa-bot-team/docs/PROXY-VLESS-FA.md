# استفاده از VLESS (Xray) برای رساندن ربات‌ها به تلگرام

## ایده در یک خط

سرور Ferdowsi **کلاینت** Xray می‌شود → از طریق VLESS به سرور خارج وصل می‌شود → ترافیک تلگرام از تونل بیرون می‌رود. ربات‌ها بدون تغییر کد کار می‌کنند.

```
[parsa-bot-team] → 127.0.0.1:10809 (HTTP inbound) → Xray (VLESS) → سرور خارج → api.telegram.org
```

> ⚠️ نکتهٔ مهم: **VLESS خودش پروکسی HTTP نیست.** Node فقط پروکسی HTTP را می‌شناسد (`NODE_USE_ENV_PROXY`)، پس در تنظیمات Xray حتماً یک inbound از نوع `http` باز کن. SOCKS تنها کافی نیست.

---

## ۱) Xray را نصب کن

```bash
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install
xray version
```

سرویسش خودکار نصب می‌شود (`systemctl status xray`).

## ۱.۵) راه سریع‌تر: از لینک اشتراک، کانفیگ بساز

اگر لینک `vless://...` داری (از اپ VPN روی گوشی، `v2rayNG`، `Streisand` یا پنل)، لازم نیست کانفیگ را دستی بنویسی:

```bash
cd ~/kartoniya-bots/tools/parsa-bot-team

# فقط نمایش
node scripts/link-to-xray.mjs "vless://uuid@host:port?type=tcp&security=reality&...#name"

# نوشتن فایل
node scripts/link-to-xray.mjs "vless://..." --write

# نصب مستقیم و ری‌استارت Xray
node scripts/link-to-xray.mjs "vless://..." --install
```

اسکریپت خودش دو inbound محلی (`socks 10808` و **`http 10809`**) را اضافه می‌کند — همان چیزی که Node لازم دارد.

> لینک اشتراک مثل رمز است؛ در چت یا جای عمومی نفرست. اگر جایی منتشر شد، از پنل، UUID را عوض کن.

### Shadowsocks (`ss://`) هم پشتیبانی می‌شود

```bash
node scripts/link-to-xray.mjs "ss://base64(method:password)@host:port#name" --install
```

هر دو قالب رایج (userinfo base64 و `method:password` ساده) و قالب قدیمی (کل بدنه base64) خوانده می‌شود. رمزنگاری‌های `aes-128/256-gcm`، `chacha20-ietf-poly1305` و `2022-blake3-*` قبول‌اند؛ کانفیگ‌های نیازمند `plugin` (obfs / v2ray-plugin) رد می‌شوند چون Xray بدون افزونهٔ اضافی اجرایشان نمی‌کند.

> ⚠️ **کانفیگ‌های رایگان کانال‌های تلگرامی برای ربات دائمی مناسب نیستند.** ترافیک ربات از سرور یک غریبه می‌گذرد؛ TLS خودِ توکن را محافظت می‌کند، اما اپراتور مقصد و حجم و زمان ترافیک را می‌بیند، ممکن است لاگ بگیرد یا سرور هر چند ساعت عوض شود و ربات بی‌صدا بخوابد. برای تست خوب‌اند؛ برای ۲۴/۷ سرور خودت را بگذار.

### MTProto proxy به کار نمی‌آید

لینک‌هایی مثل `https://t.me/proxy?server=...&secret=...` پروکسی **MTProto** هستند؛ فقط ترافیک خودِ اپ تلگرام را عبور می‌دهند و برای Bot API (که HTTPS معمولی است) کار نمی‌کنند. برای ربات‌ها به HTTP/SOCKS proxy نیاز است، نه MTProto.

## ۲) تنظیمات کلاینت

فایل `/usr/local/etc/xray/config.json` را باز کن:

```bash
sudo nano /usr/local/etc/xray/config.json
```

این قالب را بگذار و فقط مقادیر `<...>` را پر کن (از پنل/سرور VLESS خودت: address، port، id، و اگر Reality است: publicKey/shortId/serverName):

```json
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "tag": "socks-in",
      "listen": "127.0.0.1",
      "port": 10808,
      "protocol": "socks",
      "settings": { "udp": false }
    },
    {
      "tag": "http-in",
      "listen": "127.0.0.1",
      "port": 10809,
      "protocol": "http"
    }
  ],
  "outbounds": [
    {
      "tag": "vless-out",
      "protocol": "vless",
      "settings": {
        "vnext": [
          {
            "address": "<SERVER_ADDRESS>",
            "port": <SERVER_PORT>,
            "users": [
              {
                "id": "<UUID>",
                "encryption": "none",
                "flow": "xtls-rprx-vision"
              }
            ]
          }
        ]
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "serverName": "<SNI>",
          "fingerprint": "chrome",
          "publicKey": "<PUBLIC_KEY>",
          "shortId": "<SHORT_ID>"
        }
      }
    }
  ]
}
```

اگر اتصالت **VLESS + TLS + WebSocket** است، به‌جای `reality`:

```json
"security": "tls",
"tlsSettings": { "serverName": "<DOMAIN>" },
"network": "ws",
"wsSettings": { "path": "/<PATH>", "headers": { "Host": "<DOMAIN>" } }
```

بعد:

```bash
sudo systemctl restart xray
ss -ltnp | grep -E '10808|10809'     # باید هر دو روی 127.0.0.1 گوش بدهند
```

## ۳) تست تونل — قبل از دست‌زدن به ربات‌ها

```bash
# با پروکسی HTTP
curl -sS -m 15 --proxy http://127.0.0.1:10809 -o /dev/null -w "%{http_code}\n" https://api.telegram.org
# باید 404 (یا 200) بدهد — نه 000

# با SOCKS (فقط برای مقایسه؛ Node از آن استفاده نمی‌کند)
curl -sS -m 15 --proxy socks5h://127.0.0.1:10808 -o /dev/null -w "%{http_code}\n" https://api.telegram.org
```

اگر `404` گرفتی، تونل سالم است.

## ۴) به ربات‌ها وصلش کن

در `.env` این دو خط را اضافه کن:

```env
HTTPS_PROXY=http://127.0.0.1:10809
NODE_USE_ENV_PROXY=1
```

> `NODE_USE_ENV_PROXY` فقط در **Node 24+** پشتیبانی می‌شود (نسخهٔ تو `v24.24.0` است ✓). این متغیر باید **قبل از شروع Node** ست شده باشد؛ اگر سرویس systemd داری، `EnvironmentFile=.env` خودش این کار را می‌کند.

تست:

```bash
# در همان پوشه، در یک ترمینال
HTTPS_PROXY=http://127.0.0.1:10809 NODE_USE_ENV_PROXY=1 npm run doctor
```

باید همهٔ ربات‌ها ✅ شوند. بعد:

```bash
bash scripts/deploy-service.sh      # اگر سرویس دائمی می‌خواهی
# یا
HTTPS_PROXY=http://127.0.0.1:10809 NODE_USE_ENV_PROXY=1 npm run run
```

## ۵) اگر پروکسی‌ات HTTP نیست

- **SOCKS داری فقط:** یک پل کوچک بزن:
  ```bash
  sudo apt install -y privoxy
  # در /etc/privoxy/config:
  #   forward-socks5t / 127.0.0.1:10808 .
  #   listen-address 127.0.0.1:8118
  sudo systemctl restart privoxy
  HTTPS_PROXY=http://127.0.0.1:8118 NODE_USE_ENV_PROXY=1 npm run doctor
  ```
- **VLESS/WireGuard با تونل کامل (TUN) داری:** با `sing-box` یا `xray` + `tun` می‌توانی کل ترافیک سرور را تونل کنی؛ آن‌وقت هیچ متغیر پروکسی لازم نیست. غیرفعال کردن موقت برای عیب‌یابی سخت‌تر است، پس برای شروع روش HTTP proxy ساده‌تر است.

## ۶) نکات امنیتی

- inboundهای `10808` و `10809` را روی `127.0.0.1` بگذار، نه `0.0.0.0` — وگرنه سرورت پروکسی باز می‌شود.
- `ufw allow OpenSSH` و بقیهٔ پورت‌ها بسته.
- VLESS/Reality خودش رمزنگاری دارد، اما توکن ربات‌ها همان‌جاست که بود: فقط در `.env`.
- اگر پنل اشتراک داری (مثل پنل‌های ۳x-ui)، از همان UUID و پارامترها استفاده کن؛ فقط inbound محلی HTTP را خودت اضافه کن.

## عیب‌یابی

| نشانه | علت | کار |
| --- | --- | --- |
| `curl --proxy ...` → `000` | Xray بالا نیست یا config غلط | `sudo journalctl -u xray -n 50` |
| curl کار می‌کند ولی Node نه | `NODE_USE_ENV_PROXY` ست نشده یا Node < 24 | `node -v` و متغیر را قبل از اجرا ست کن |
| `407 Proxy Authentication Required` | پروکسی رمز می‌خواهد | `HTTPS_PROXY=http://user:pass@127.0.0.1:10809` |
| ربات‌ها وصل شدند ولی کند | تونل/سرور دور | سرور نزدیک‌تر یا `mux` در Xray |
| `ECONNREFUSED 127.0.0.1:10809` | inbound HTTP باز نیست | بخش `http-in` در config |
