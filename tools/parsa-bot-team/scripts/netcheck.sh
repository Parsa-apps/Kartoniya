#!/usr/bin/env bash
# بررسی دسترسی سرور به Bot API تلگرام — بدون نیاز به توکن
# اجرا:  bash scripts/netcheck.sh
set -u

API="${TELEGRAM_API_BASE:-https://api.telegram.org}"
CONTROL="https://github.com"
TIMEOUT=8

c_ok="\033[32m"; c_bad="\033[31m"; c_warn="\033[33m"; c_off="\033[0m"

probe() { # probe <url> [curl flags...]
  local url="$1"; shift
  local code
  code="$(curl -sS -m "$TIMEOUT" -o /dev/null -w '%{http_code}' "$@" "$url" 2>/dev/null)"
  if [ -z "$code" ]; then echo "fail"; else echo "$code"; fi
}

verdict() { printf "\n%b== نتیجه ==%b\n%s\n\n" "$c_warn" "$c_off" "$1"; }

echo "── بررسی شبکه برای تلگرام ─────────────────────────"
echo "API:          $API"
echo "کنترل (GitHub): $CONTROL"
printf "curl:         %s\n" "$(command -v curl >/dev/null && curl --version | head -1 || echo 'نصب نیست')"
printf "node:         %s\n\n" "$(command -v node >/dev/null && node -v || echo 'نصب نیست')"

echo "── DNS ────────────────────────────────────────────"
V4_LIST="$(getent ahostsv4 api.telegram.org 2>/dev/null | awk '{print $1}' | sort -u | tr '\n' ' ')"
V6_LIST="$(getent ahostsv6 api.telegram.org 2>/dev/null | awk '{print $1}' | sort -u | tr '\n' ' ')"
[ -z "$V4_LIST" ] && V4_LIST="$(getent ahosts api.telegram.org 2>/dev/null | awk '$1 ~ /^[0-9]+\./ {print $1}' | sort -u | tr '\n' ' ')"
echo "A    (IPv4): ${V4_LIST:-—}"
echo "AAAA (IPv6): ${V6_LIST:-—}"

echo
echo "── اتصال ──────────────────────────────────────────"
V4_CODE="$(probe "$API" -4)"
V6_CODE="$(probe "$API" -6)"
CTRL_CODE="$(probe "$CONTROL")"
printf "IPv4 به تلگرام: %s\n" "$V4_CODE"
printf "IPv6 به تلگرام: %s\n" "$V6_CODE"
printf "کنترل GitHub:   %s\n" "$CTRL_CODE"

control_ok=false
case "$CTRL_CODE" in 2*|3*|4*) control_ok=true ;; esac
tg_ok=false
case "$V4_CODE$V6_CODE" in *404*|*200*|*403*) tg_ok=true ;; esac

if $tg_ok; then
  verdict "✅ مسیر تلگرام از این سرور باز است. اگر ربات‌ها باز هم «fetch failed» می‌دهند،
   DNS را برای Node یکدست کنید:  NODE_OPTIONS=--dns-result-order=ipv4first npm run run"
elif $control_ok; then
  case "$V4_CODE" in
    404|200) verdict "⚠️ IPv4 باز است ولی IPv6 بسته — یعنی Node ممکن است IPv6 را انتخاب کند و تایم‌اوت شود.
   راه‌حل:  NODE_OPTIONS=--dns-result-order=ipv4first npm run run
   (و برای دائمی شدن این خط را در .env بگذارید)" ;;
    *)
      if [ "${V6_CODE}" = "404" ] || [ "${V6_CODE}" = "200" ]; then
        verdict "⚠️ فقط IPv6 باز است. اینترنت سرور سالم است ولی Telegram روی IPv4 بسته است.
   راه‌حل: پروکسی یا انتقال به سرور دیگر (بخش «سرور به تلگرام وصل نمی‌شود» در docs/RAHNAMA-FA.md)"
      else
        verdict "❌ اینترنت سرور سالم است (GitHub پاسخ داد) ولی api.telegram.org از هر دو مسیر بسته است.
   یعنی فیلترینگ/مسدودسازی در سطح شبکه — نه مشکل توکن و نه مشکل کد.
   گزینه‌ها:
     ۱) پروکسی:  HTTPS_PROXY=http://127.0.0.1:8080 NODE_USE_ENV_PROXY=1 npm run run
     ۲) Bot API روی سرور در دسترس:  TELEGRAM_API_BASE=https://botapi.example.com
     ۳) انتقال ربات‌ها به سروری خارج از شبکهٔ محدود (مطمئن‌ترین راه)"
      fi ;;
  esac
else
  verdict "❌ حتی GitHub هم از این سرور در دسترس نیست. مشکل اتصال عمومی سرور است
   (مسیر خروجی، DNS یا فایروال). اول اینترنت سرور را درست کنید."
fi

# ── پروکسی ─────────────────────────────────────────────
PROXY="${HTTPS_PROXY:-${https_proxy:-${HTTP_PROXY:-${http_proxy:-${ALL_PROXY:-${all_proxy:-}}}}}}"
echo
echo "── پروکسی ─────────────────────────────────────────"
LOCAL_PORTS="$(ss -ltn 2>/dev/null | awk 'NR>1 {print $4}' | sed 's/.*://' | sort -un | tr '\n' ' ')"
echo "پورت‌های محلی باز: ${LOCAL_PORTS:-—}"
if [ -n "$PROXY" ]; then
  echo "متغیر پروکسی: $PROXY"
  P_CODE="$(probe "$API" --proxy "$PROXY")"
  printf "curl از طریق پروکسی → تلگرام: %s\n" "$P_CODE"
  case "$P_CODE" in
    404|200|403) verdict "✅ تونل پروکسی کار می‌کند. الان ربات‌ها را با پروکسی اجرا کنید:
   HTTPS_PROXY=$PROXY NODE_USE_ENV_PROXY=1 npm run run
   (یا هر دو را در .env بگذارید تا سرویس systemd هم استفاده کند)" ;;
    407) verdict "⚠️ پروکسی رمز می‌خواهد: HTTPS_PROXY=http://user:pass@host:port" ;;
    *) verdict "❌ پروکسی پاسخ نداد. Xray/سرویس پروکسی را چک کنید (journalctl -u xray -n 50).
   راهنمای VLESS: docs/PROXY-VLESS-FA.md" ;;
  esac

  if command -v node >/dev/null 2>&1; then
    NODE_RESULT="$(API="$API" HTTPS_PROXY="$PROXY" NODE_USE_ENV_PROXY=1 node -e '
      fetch(process.env.API).then(r => console.log("ok " + r.status)).catch(e => console.log("fail " + (e.cause && e.cause.code ? e.cause.code : e.message)));
    ' 2>/dev/null || echo 'fail node')"
    printf "Node (با NODE_USE_ENV_PROXY) → تلگرام: %s\n" "$NODE_RESULT"
    case "$NODE_RESULT" in
      ok\ *) : ;;
      *) printf "\033[33m! Node نتوانست از پروکسی عبور کند — آدرس/پورت پروکسی را چک کنید (NODE_USE_ENV_PROXY به Node 24+ نیاز دارد، نسخهٔ فعلی: %s)\033[0m\n" "$(node -v)" ;;
    esac
  fi
else
  echo "متغیر HTTPS_PROXY تنظیم نشده است."
  case " $LOCAL_PORTS " in
    *" 10809 "*|*" 8118 "*|*" 8080 "*|*" 3128 "*) printf "\033[33m! روی این سرور پورت پروکسی محلی باز است؛ اگر Xray/Privoxy دارید:\033[0m\n   HTTPS_PROXY=http://127.0.0.1:10809 bash scripts/netcheck.sh\n" ;;
    *) echo "اگر VLESS/Xray داری، اول یک inbound از نوع http روی 127.0.0.1 باز کن: docs/PROXY-VLESS-FA.md" ;;
  esac
fi

echo
echo "برای تست دقیق با توکن خودتان (توکن را جایی منتشر نکنید):"
echo "  curl -sS -m 10 \"$API/bot<TOKEN>/getMe\""
