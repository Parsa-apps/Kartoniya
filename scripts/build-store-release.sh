#!/usr/bin/env bash
# Store-only assembly: no debug fallback, no publishing, no keys in artifacts.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."

# Refuse to create an empty/legacy store catalog, before loading signing secrets.
flutter test --no-pub test/store_release_catalog_test.dart \
  --dart-define=KARTONIYA_REQUIRE_RELEASE_CATALOG=true

for name in KARTONIYA_KEYSTORE_BASE64 KARTONIYA_STORE_PASSWORD \
  KARTONIYA_KEY_PASSWORD KARTONIYA_KEY_ALIAS KARTONIYA_CERT_SHA256; do
  if [[ -z ${!name:-} ]]; then
    echo "Missing release signing setting: $name" >&2
    exit 2
  fi
done

expected="$(printf '%s' "$KARTONIYA_CERT_SHA256" | tr -d ':[:space:]' | tr '[:upper:]' '[:lower:]')"
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid certificate SHA-256." >&2; exit 2; }

if [[ -e android/key.properties || -L android/key.properties ]]; then
  echo "Refusing to overwrite an existing android/key.properties." >&2
  exit 2
fi
umask 077
key_dir="$(mktemp -d "${RUNNER_TEMP:-/tmp}/kartoniya-sign.XXXXXXXX")"
created_properties=0
cleanup() {
  if [[ "$created_properties" == 1 ]]; then rm -f android/key.properties; fi
  rm -rf -- "$key_dir"
}
trap cleanup EXIT
export KARTONIYA_STORE_FILE="$key_dir/release.jks"
printf '%s' "$KARTONIYA_KEYSTORE_BASE64" | base64 --decode > "$KARTONIYA_STORE_FILE"
unset KARTONIYA_KEYSTORE_BASE64

# Confirm this exact key/certificate before ever building an APK.
keytool -exportcert -alias "$KARTONIYA_KEY_ALIAS" \
  -keystore "$KARTONIYA_STORE_FILE" -storepass:env KARTONIYA_STORE_PASSWORD \
  -file "$key_dir/cert.der" >/dev/null
actual="$(sha256sum "$key_dir/cert.der" | cut -d' ' -f1)"
[[ "$actual" == "$expected" ]] || { echo "Signing certificate fingerprint mismatch." >&2; exit 3; }
if keytool -printcert -file "$key_dir/cert.der" | grep -qi 'CN=Android Debug'; then
  echo "A debug certificate cannot be used for a store build." >&2
  exit 3
fi

# Encode secret values safely as Java Properties, including whitespace and
# non-ASCII. Exclusive creation avoids clobbering caller-managed files.
created_properties=1
python3 - <<'PY'
import os
from pathlib import Path

def java_string(value):
    raw = value.encode("utf-16-be")
    return "".join("\\u%04x" % int.from_bytes(raw[i:i+2], "big")
                   for i in range(0, len(raw), 2))

values = {
    "storeFile": os.environ["KARTONIYA_STORE_FILE"],
    "storePassword": os.environ["KARTONIYA_STORE_PASSWORD"],
    "keyPassword": os.environ["KARTONIYA_KEY_PASSWORD"],
    "keyAlias": os.environ["KARTONIYA_KEY_ALIAS"],
}
with Path("android/key.properties").open("x", encoding="ascii") as handle:
    for key, value in values.items():
        handle.write(f"{key}={java_string(value)}\n")
PY
unset KARTONIYA_STORE_PASSWORD KARTONIYA_KEY_PASSWORD KARTONIYA_KEY_ALIAS
export KARTONIYA_REQUIRE_RELEASE_SIGNING=true

store="${KARTONIYA_BILLING_STORE:-qa}"
case "$store" in qa|bazaar|myket) ;; *) echo "Unknown billing store." >&2; exit 2;; esac
defines=(--dart-define=KARTONIYA_STORE_RELEASE=true)
[[ "$store" != bazaar ]] || defines+=(--dart-define=KARTONIYA_DISTRIBUTION=bazaar)
if [[ ${KARTONIYA_ENABLE_LIVE_BILLING:-false} == true ]]; then
  [[ "$store" != qa ]] || { echo "Configure a real store before enabling billing." >&2; exit 2; }
  for name in KARTONIYA_BILLING_MERCHANT_KEY KARTONIYA_BILLING_GRANT_PUBLIC_KEY KARTONIYA_BILLING_VERIFIER_URL; do
    [[ -n ${!name:-} ]] || { echo "Missing billing setting: $name" >&2; exit 2; }
  done
  defines+=(--dart-define=KARTONIYA_ENABLE_MONETIZATION=true)
fi
flutter build apk --release --no-pub "${defines[@]}"
flutter build appbundle --release --no-pub "${defines[@]}"

apk=build/app/outputs/flutter-apk/app-release.apk
aab=build/app/outputs/bundle/release/app-release.aab
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[[ -n "$sdk" ]] || { echo "Android SDK not configured." >&2; exit 4; }
apksigner="$(find "$sdk/build-tools" -type f -name apksigner | sort -V | tail -n1)"
[[ -x "$apksigner" ]] || { echo "apksigner missing." >&2; exit 4; }

apk_cert="$("$apksigner" verify --print-certs "$apk" | awk '/Signer #1 certificate SHA-256 digest:/ {print $NF}')"
[[ "$apk_cert" == "$expected" ]] || { echo "APK certificate verification failed." >&2; exit 4; }
bundle_sig="$(jarsigner -verify "$aab")"
grep -q 'jar verified\.' <<< "$bundle_sig" || { echo "Bundle signature verification failed." >&2; exit 4; }
aab_cert="$(keytool -printcert -jarfile "$aab" | awk '/SHA256:/ {print $NF;exit}' | tr -d ':' | tr '[:upper:]' '[:lower:]')"
[[ "$aab_cert" == "$expected" ]] || { echo "Bundle certificate verification failed." >&2; exit 4; }

# No signing material is included. Output files are safe to distribute.
mkdir -p dist/store
cp "$apk" dist/store/Kartoniya-store.apk
cp "$aab" dist/store/Kartoniya-store.aab
(cd dist/store && sha256sum Kartoniya-store.apk Kartoniya-store.aab > SHA256SUMS.txt)
printf '%s\n' "Verified release certificate SHA-256: $expected"
