#!/bin/zsh
# Build CodingPlanMonitor.app and a distributable zip from the SwiftPM executable.
set -euo pipefail
cd "$(dirname "$0")/.."

PRODUCT="CodingPlanMonitor"
APP="dist/CodingPlanMonitor.app"
ZIP="dist/CodingPlanMonitor-0.1.0-macos-$(uname -m).zip"

swift build -c release --product "$PRODUCT"
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN="$BIN_DIR/$PRODUCT"

if [[ -d "$APP" ]]; then
  rm -rf "$APP"
fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$PRODUCT"
chmod +x "$APP/Contents/MacOS/$PRODUCT"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [[ -f Resources/AppIcon.icns ]]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP" >/dev/null
  codesign --verify --deep --strict "$APP"
  echo "ad-hoc signed: $APP"
fi

if [[ -f "$ZIP" ]]; then
  rm -f "$ZIP"
fi
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "app: $APP"
echo "zip: $ZIP"
