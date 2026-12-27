#!/usr/bin/env bash
# نصب تیم ربات‌ها به‌عنوان سرویس systemd (اجرای دائمی و ری‌استارت خودکار)
#
#   bash scripts/deploy-service.sh            # نصب
#   bash scripts/deploy-service.sh --dry-run  # فقط نمایش فایل سرویس
#
# پیش‌نیاز: Node 20+، فایل .env پر شده، bots.json موجود.
set -euo pipefail

SERVICE="parsa-bot-team"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NODE_BIN="$(command -v node || true)"
DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1

fail() { printf "\033[31m✗ %s\033[0m\n" "$1" >&2; exit 1; }
ok() { printf "\033[32m✓ %s\033[0m\n" "$1"; }

[ -n "$NODE_BIN" ] || fail "Node نصب نیست. مثال:  sudo apt install -y nodejs  (یا نصب از nodesource)"
NODE_MAJOR="$("$NODE_BIN" -v | sed 's/v\([0-9]*\).*/\1/')"
[ "$NODE_MAJOR" -ge 20 ] || fail "Node 20 یا بالاتر لازم است (نسخهٔ فعلی: $("$NODE_BIN" -v))"
ok "Node $("$NODE_BIN" -v) — $NODE_BIN"

if [ "$DRY" = "1" ]; then
  [ -f "$DIR/.env" ] || printf "\033[33m! .env هنوز ساخته نشده (حالت پیش‌نمایش)\033[0m\n"
else
  [ -f "$DIR/.env" ] || fail ".env پیدا نشد. اول: npm run init  و بعد توکن‌ها را داخلش بگذارید"
  [ -f "$DIR/bots.json" ] || fail "bots.json پیدا نشد. اول: npm run init"
  grep -q '^CONDUCTOR_TOKEN=.\+' "$DIR/.env" || fail "CONDUCTOR_TOKEN در .env خالی است"
  ok ".env و bots.json آماده‌اند"
fi

RUN_USER="${SUDO_USER:-$(id -un)}"
[ "$RUN_USER" = "root" ] && RUN_USER="root"

UNIT_FILE="/etc/systemd/system/${SERVICE}.service"
UNIT_CONTENT="[Unit]
Description=Parsa Apps Telegram bot team (conductor + dashboard)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=${RUN_USER}
WorkingDirectory=${DIR}
EnvironmentFile=${DIR}/.env
ExecStart=${NODE_BIN} src/index.js run
Restart=always
RestartSec=5
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target"

if [ "$DRY" = "1" ]; then
  echo "── فایل سرویس (پیش‌نمایش) ──"
  echo "$UNIT_CONTENT"
  echo
  echo "مسیر مقصد: $UNIT_FILE"
  exit 0
fi

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

echo "$UNIT_CONTENT" | $SUDO tee "$UNIT_FILE" >/dev/null
$SUDO systemctl daemon-reload
$SUDO systemctl enable --now "$SERVICE" >/dev/null
sleep 1
ok "سرویس نصب و اجرا شد"

echo
echo "وضعیت:      sudo systemctl status ${SERVICE} --no-pager"
echo "لاگ زنده:   sudo journalctl -u ${SERVICE} -f"
echo "ری‌استارت:   sudo systemctl restart ${SERVICE}"
echo "توقف:       sudo systemctl stop ${SERVICE}"
echo
echo "دسترسی امن به داشبورد (بدون باز کردن پورت روی اینترنت):"
echo "  ۱) در .env بگذارید:  DASHBOARD_HOST=127.0.0.1"
echo "  ۲) از کامپیوتر خودتان:  ssh -L 8787:127.0.0.1:8787 $(whoami)@<آی‌پی‌سرور>"
echo "  ۳) مرورگر:  http://localhost:8787"
