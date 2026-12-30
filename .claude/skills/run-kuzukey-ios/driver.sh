#!/usr/bin/env bash
set -euo pipefail

OUT="${RUN_DIR:-${TMPDIR:-/tmp}/run-kuzukey-ios}"
UDID_FILE="$OUT/udid"
APP="$OUT/DerivedData/Build/Products/Debug-iphonesimulator/azooKey.app"
APP_ID=com.kuzukey.app
mkdir -p "$OUT"

udid() { cat "$UDID_FILE"; }

launch() {
  xcrun simctl launch --terminate-running-process "$(udid)" "$APP_ID" -AppleLanguages "(ja)" -AppleLocale ja_JP
}

shot() { xcrun simctl io "$(udid)" screenshot "$OUT/$1.png"; }

case "${1:-}" in
  setup)
    runtime="${RUNTIME:-$(xcrun simctl list runtimes | awk '/^iOS 26/ {r=$NF} END {print r}')}"
    [ -f "$UDID_FILE" ] || xcrun simctl create run-kuzukey-ios "${DEVICE_TYPE:-iPhone 17}" $runtime >"$UDID_FILE"
    xcrun simctl bootstatus "$(udid)" -b
    ;;
  build)
    xcodebuild build -project azooKey.xcodeproj -scheme MainApp \
      -destination "generic/platform=iOS Simulator" -derivedDataPath "$OUT/DerivedData" ARCHS=arm64 \
      CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= >"$OUT/build.log" 2>&1 ||
      { grep -E "error:|BUILD FAILED" "$OUT/build.log" | head -20; exit 1; }
    grep "BUILD SUCCEEDED" "$OUT/build.log"
    ;;
  onboard)
    xcrun simctl install "$(udid)" "$APP"
    launch
    sleep 8
    shot 1-before
    xcrun simctl spawn "$(udid)" defaults write -g AppleKeyboards -array "$APP_ID.keyboard" "ja_JP-Kana@sw=Kana;hw=Automatic"
    xcrun simctl spawn "$(udid)" defaults write -g AppleKeyboardsExpanded -int 1
    xcrun simctl shutdown "$(udid)"
    xcrun simctl bootstatus "$(udid)" -b
    launch
    sleep 12
    shot 2-after
    echo "shots: $OUT/1-before.png $OUT/2-after.png"
    ;;
  launch)
    launch
    ;;
  shot)
    shot "${2:-screen}"
    ;;
  cleanup)
    if [ -f "$UDID_FILE" ]; then
      xcrun simctl shutdown "$(udid)" 2>/dev/null || true
      xcrun simctl delete "$(udid)"
      rm -f "$UDID_FILE"
    fi
    ;;
  *)
    echo "usage: driver.sh setup|build|onboard|launch|shot [name]|cleanup" >&2
    exit 2
    ;;
esac
