# سرور تأیید خرید دائمی کارتونیا پلاس

این سرویس Python قرارداد واقعی برنامه را پیاده می‌کند: POST به `/v1/verify` و بازگرداندن `signedGrant` با امضای RSA-SHA256. پاسخ فقط از روی رسید معتبر امضاشدهٔ فروشگاه و وضعیت خرید دریافت‌شده از API همان فروشگاه ساخته می‌شود. تنها محصول `kartoniya_plus_lifetime` و نوع غیرمصرفی `inapp` پذیرفته می‌شود. تمدید خودکار و اشتراک دوره‌ای نداریم.

## مسیرهای رسمی تأیید شده
- **بازار:** [بررسی خرید درون‌برنامه‌ای](https://developers.cafebazaar.ir/fa/document/in-app-billing/api/validation/) و [راه‌اندازی API جدید](https://developers.cafebazaar.ir/fa/document/in-app-billing/api/setting-up-new/). مسیر GET رسمی و هدر CAFEBAZAAR-PISHKHAN-API-SECRET؛ وضعیت خرید ۰ و مصرف‌نشده ۱. اگر API رسمی `not_found` بدهد، مجوز صادر نمی‌شود؛ خطاهای زیرساختی منجر به حذف خودکار مجوز قبلی نمی‌شوند.
- **مایکت:** [نمونهٔ رسمی مایکت](https://github.com/myketstore/billing-sample-web/blob/main/app.py) مسیر POST به `https://developer.myket.ir/api/partners/applications/{package}/purchases/products/{sku}/verify`، هدر X-Access-Token و body شامل tokenId را مستند کرده است؛ وضعیت خرید صحیح عدد ۰ است.
- این مسیرها به حساب واقعی فروشنده هنوز متصل نشده‌اند. سرویس با پیکربندی پیش‌فرض هیچ خریدی را فعال نمی‌کند. `purchasableIds` به صورت امضاشده تنها SKU دارای پیکربندی تأیید را اعلام می‌کند.
- نمونه دارای ۱۱ تست خودکار برای امضا، رسید نامعتبر، خرید لغوشده، وضعیت مصرف، عدم امکان اشتراک دوره‌ای، ورودی اشتباه و پاسخ امضاشده است.

## پیش‌نیاز و راه‌اندازی امن
۱. Python 3.10+ یا Docker. برای آزمون محلی:
```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
python -m unittest -v test_verifier
```
۲. کلید مستقل امضای مجوزها را **روی سرور مالک** بسازید؛ این کلید با کلید امضای APK متفاوت است:
```bash
umask 077
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out kartoniya-entitlement.pem
openssl pkey -in kartoniya-entitlement.pem -pubout -outform DER | base64 -w0
```
کلید خصوصی فقط در سرور بماند. فقط خروجی **کلید عمومی** به ساخت اپ داده می‌شود.
۳. `.env.example` را در محیط امن پر کنید. برای هر فروشگاه، SKU غیرمصرفی را ایجاد و توکن اختصاصی برنامه و کلید عمومی RSA رسید را تنظیم کنید. `*_CONTRACT_CONFIRMED=true` و `*_LIFETIME_ENABLED=true` فقط بعد از آزمون واقعی حساب مرچنت فعال شوند. برای بازار BAZAAR_ACCESS_TOKEN همان API secret اختصاصی برنامه است که از API پیشخان جدید دریافت می‌شود. هیچ توکن فروشنده در APK یا Git قرار نگیرد.
۴. پشت HTTPS reverse proxy با محدودیت درخواست (مثلاً ۱۰ درخواست اعتبارسنجی در دقیقه برای هر IP) و اندازهٔ بدنهٔ ۶۴KB اجرا شود. کلید را read-only mount کنید؛ برای UID 10001 قابل خواندن باشد:
```bash
docker build -t kartoniya-plus-verifier .
docker run -d --name kartoniya-plus-verifier --restart unless-stopped \
  -p 127.0.0.1:8765:8080 --env-file .env \
  --mount type=bind,src=/secure/path/kartoniya-entitlement.pem,dst=/run/secrets/kartoniya-entitlement.pem,readonly \
  kartoniya-plus-verifier
```
URL عمومی `https://YOUR-HOST/v1/verify` و کلید عمومی در ساخت اپ تنظیم می‌شوند. `/health` صرفاً سلامت پردازش را نشان می‌دهد. اطلاعات پروفایل کودک به این سرور ارسال نمی‌شود؛ بدنهٔ درخواست، receipt، token، signature و کلیدها را در لاگ‌ها ثبت نکنید.

## قرارداد
درخواست: `{protocolVersion:1,store,package,installationId,receipts:[{productId,token,originalJson,signature,kind}]}`. پاسخ: `{signedGrant:"base64url(payload).base64url(signature)"}`. payload شامل نسخه، پکیج، فروشگاه، شناسه نصب، زمان صدور، اعتبار کوتاه بررسی خرید، `plusUntilMs:null`، `packIds` (یا خالی یا فقط SKU دائمی) و SKUهای قابل خرید است. مجوز امضاشدهٔ دائمی امکان بازی آفلاین را می‌دهد. در همگام‌سازی آنلاین بعدی، فروشگاه می‌تواند برگشت وجه را گزارش کند و snapshot جدید دسترسی را حذف کند. بازیابی بعد از نصب تازه مستلزم همان حساب فروشگاه و اینترنت است.
سرور مالکیت رسید امضاشده و معتبر را می‌سنجد، نه هویت مستقل دارندهٔ حساب؛ در صورت نیاز به حساب خانوادگی چنددستگاهی، سامانهٔ تولید باید سیاست روشن محدودیت اشتراک‌گذاری رسید و احراز هویت والد را اضافه کند.

## مانع فعال‌سازی واقعی
زیرساخت سرور و کد ساخته شده، نه حساب مرچنت و نه قیمت یا ارسال نسخه به فروشگاه. قبل از فعال‌سازی واقعی، خرید موفق، ناموفق، لغو، بازیابی، آفلاین و برگشت وجه روی گوشی دارای همان فروشگاه آزموده شوند.

### کلید RSA قدیمی مایکت

کلید عمومی صادرشده در پنل مایکت ممکن است ۱۰۲۴ بیتی باشد. فقط برای همان کلید رسمی، پس از بررسی پنل، `MYKET_ALLOW_LEGACY_RSA1024=true` را تنظیم کنید. پیش‌فرض خاموش است؛ کلید فروشگاه بازار همچنان حداقل ۲۰۴۸ بیت و کلید مستقل امضای مجوز سرور حداقل ۳۰۷۲ بیت است. رسید مایکت حتی با این گزینه بدون تأیید موفق API رسمی و احراز هویت‌شدهٔ مایکت هیچ مجوزی ایجاد نمی‌کند. مقدار `developerPayload` در پاسخ API نیز در صورت وجود باید با رسید امضاشده یکی باشد. این گزینه جایگزین آزمون واقعی خرید/بازگردانی/لغو نیست.
