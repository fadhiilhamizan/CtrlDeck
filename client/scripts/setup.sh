#!/usr/bin/env bash
# CtrlDeck client bootstrap (macOS/Linux) — run once after installing Flutter.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter SDK not found on PATH — https://docs.flutter.dev/get-started/install" >&2
  exit 1
fi

echo "[1/4] flutter create (adds missing platform files; existing source is preserved)"
flutter create --platforms android --org com.ctrldeck --project-name ctrldeck .

rm -f test/widget_test.dart

echo "[2/4] Injecting Android permissions"
manifest="android/app/src/main/AndroidManifest.xml"
perms=(
  android.permission.INTERNET
  android.permission.ACCESS_NETWORK_STATE
  android.permission.ACCESS_WIFI_STATE
  android.permission.CHANGE_WIFI_MULTICAST_STATE
  android.permission.VIBRATE
  android.permission.CAMERA
)
for p in "${perms[@]}"; do
  if ! grep -q "$p" "$manifest"; then
    sed -i.bak "s|<application|<uses-permission android:name=\"$p\" />\n    <application|" "$manifest"
  fi
done
rm -f "$manifest.bak"

echo "[3/4] Ensuring minSdk >= 23"
for gradle in android/app/build.gradle.kts android/app/build.gradle; do
  [ -f "$gradle" ] || continue
  sed -i.bak -e 's/minSdk = flutter.minSdkVersion/minSdk = 23/' \
             -e 's/minSdkVersion flutter.minSdkVersion/minSdkVersion 23/' "$gradle"
  rm -f "$gradle.bak"
done

echo "[4/4] flutter pub get"
flutter pub get

echo
echo "Done. Next: flutter test && flutter run"
