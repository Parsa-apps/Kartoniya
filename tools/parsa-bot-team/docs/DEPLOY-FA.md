# راه‌اندازی روی سرور — ساده‌ترین و ارزان‌ترین راه

## اول: کدام راه؟

سرور فعلی (`ferdowsi-test`) داخل شبکه‌ای است که `api.telegram.org` را مسدود می‌کند (DNS جعلی `10.10.34.35`). هیچ تنظیمی در کد این را دور نمی‌زند؛ باید یا از پروکسی رد شد یا سرور را جای دیگری گذاشت.

| راه | هزینه | سختی | مناسب برای |
| --- | --- | --- | --- |
| **VPS خارج** (Hetzner, Oracle Cloud Free, Contabo) | رایگان تا ~۴ یورو در ماه | ⭐⭐ | راه‌حل دائمی — **پیشنهاد ما** |
| **لپ‌تاپ خودت + VPN** | رایگان | ⭐ | تست سریع، استفادهٔ موقت |
| پروکسی روی همین سرور | هزینهٔ پروکسی/سرور دوم | ⭐⭐⭐ | اگر زیرساخت داری |
| Cloudflare Workers | رایگان | ⭐⭐⭐⭐ | نیاز به نسخهٔ serverless دارد (هنوز ساخته نشده) |

---

## مسیر A — VPS خارج (دائمی، پیشنهادی)

### ۱) سرور بگیر
- **ارزان و ساده:** Hetzner (آلمان/فنلاند) — پلن `CX22` حدود ۴ یورو در ماه، Ubuntu 24.04.
- **رایگان:** Oracle Cloud **Always Free** — ماشین `VM.Standard.E2.1.Micro` یا `A1.Flex`؛ رایگان می‌ماند ولی ثبت‌نام سخت‌گیر است.
- گزینه‌های دیگر: Contabo، Netcup، Vultr، Lightsail.

آنچه لازم داری: یک سرور Ubuntu 22.04/24.04 + دسترسی SSH + آی‌پی.

### ۲) وصل شو و پیش‌نیازها
```bash
ssh root@<SERVER_IP>

apt update && apt install -y git curl
curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
apt install -y nodejs
node -v      # باید v22 یا بالاتر
```

### ۳) کد را بگیر
```bash
cd /opt
git clone --branch arena/5eecc4f1-kartoniya --depth 1 https://github.com/Parsa-apps/Kartoniya.git kartoniya-bots
cd kartoniya-bots/tools/parsa-bot-team
```

### ۴) تنظیمات
```bash
npm run init
nano .env
```

حداقل این‌ها را پر کن:

```env
CONDUCTOR_TOKEN=…
BOT_SECURITY_TOKEN=…      # و بقیهٔ شش توکن
GROUP_CHAT_ID=            # فعلاً خالی؛ بعد از /id پر می‌کنیم
ADMIN_USER_IDS=شناسهٔ عددی خودت
DASHBOARD_PASSWORD=رمز-قوی
DASHBOARD_HOST=127.0.0.1
```

### ۵) بررسی اتصال
```bash
npm run doctor
```
باید همهٔ ربات‌ها ✅ باشند. اگر «اتصال به تلگرام برقرار نشد» دیدی، این سرور هم مسدود است — سرور دیگری بگیر.

### ۶) نصب به‌عنوان سرویس دائمی
```bash
bash scripts/deploy-service.sh
```

از این لحظه ربات‌ها همیشه روشن‌اند و بعد از ری‌بوت هم خودشان بالا می‌آیند:

```bash
sudo systemctl status parsa-bot-team --no-pager
sudo journalctl -u parsa-bot-team -f      # لاگ زنده
```

### ۷) شناسهٔ گروه
در گروه «پارسا اپس» بنویس:

```
/id
```

عدد منفی را در `.env` بگذار:

```env
GROUP_CHAT_ID=-1001234567890
```

و سرویس را ری‌استارت کن:

```bash
sudo systemctl restart parsa-bot-team
```

### ۸) تست نهایی
در گروه:

```
/bots
/status
/dev سلام، یک تست
/broadcast ربات‌ها وصل شدند ✅
```

### ۹) امنیت سرور (۵ دقیقه)
```bash
ufw allow OpenSSH
ufw enable
```
داشبورد را عمومی نکن (`DASHBOARD_HOST=127.0.0.1`) و از کامپیوتر خودت تونل بزن:

```bash
ssh -L 8787:127.0.0.1:8787 root@<SERVER_IP>
# بعد در مرورگر:  http://localhost:8787
```

### ۱۰) به‌روزرسانی بعدی
```bash
cd /opt/kartoniya-bots && git pull
sudo systemctl restart parsa-bot-team
```

---

## مسیر B — لپ‌تاپ خودت + VPN (سریع‌ترین تست)

1. Node 20+ نصب کن (Windows: از `nodejs.org`؛ macOS: `brew install node`).
2. VPN را وصل کن.
3. کد را بگیر و همان چهار دستور:

```bash
cd path/to/kartoniya-bots/tools/parsa-bot-team
npm run init
# توکن‌ها را در .env بگذار
npm run doctor
npm run run
```

4. در گروه `/id` و بعد `/bots` را بزن.

محدودیت: تا وقتی لپ‌تاپ روشن و VPN وصل است ربات‌ها کار می‌کنند. برای دائمی شدن، همان پوشه را به VPS منتقل کن:

```bash
# از لپ‌تاپ:
scp -r tools/parsa-bot-team root@<SERVER_IP>:/opt/parsa-bot-team
# روی سرور:
cd /opt/parsa-bot-team && npm run doctor && bash scripts/deploy-service.sh
```
(فایل `.env` و پوشهٔ `data/` را هم با خودت ببر تا تنظیمات و آمار حفظ شود.)

---

## مهاجرت و پشتیبان‌گیری

تنها چیزهای ارزشمند:

```bash
.env                 # توکن‌ها و رمزها
bots.json            # نقش‌ها
data/state.json      # روشن/خاموش، آمار، لاگ
```

```bash
tar czf parsa-bots-backup.tgz .env bots.json data/
```

هیچ‌کدام از این‌ها در گیت نیستند؛ پشتیبان را جای امن و رمزدار نگه دار (توکن داخلش است).

## عیب‌یابی سریع

| نشانه | معنا | کار |
| --- | --- | --- |
| `npm run doctor` → «اتصال به تلگرام برقرار نشد» | سرور مسدود است | `bash scripts/netcheck.sh` و انتخاب سرور دیگر |
| سرویس بالا نمی‌آید | `.env` ناقص | `sudo journalctl -u parsa-bot-team -n 50` |
| `409 Conflict` | همین توکن جای دیگری polling می‌کند | آن نمونه را خاموش کن |
| ربات در گروه جواب نمی‌دهد | ادمین نیست یا `GROUP_CHAT_ID` غلط | `/id` و ادمین کردن ربات |
| داشبورد باز نمی‌شود | `DASHBOARD_HOST=127.0.0.1` است | تونل SSH بزن |
