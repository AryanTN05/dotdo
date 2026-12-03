#!/bin/bash
# Builds build/<config>/dotdo.app with only the Command Line Tools (no Xcode). Usage: build.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."
CONFIG="${1:-release}"
swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/dotdo"
APP="build/$CONFIG/dotdo.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/dotdo"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then cp Resources/AppIcon.icns "$APP/Contents/Resources/"; fi  # made by make-icon.sh
codesign --force --sign - "$APP"  # ad-hoc signature: enough to run locally
echo "$APP"
