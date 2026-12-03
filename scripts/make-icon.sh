#!/bin/bash
# Renders the app icon (Sources/Shared/LogoMark.swift) into Resources/AppIcon.icns and docs/logo.png,
# and the iPhone app's icon when iOS/ is present.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$(scripts/build.sh debug | tail -1)"
WORK="$(mktemp -d)"
DOTDO_HOME="$WORK/home" DOTDO_ICON="$WORK/AppIcon.iconset" "$APP/Contents/MacOS/dotdo"
iconutil -c icns "$WORK/AppIcon.iconset" -o Resources/AppIcon.icns
cp "$WORK/AppIcon.iconset/icon_512x512@2x.png" docs/logo.png
if [ -d iOS/dotdo/Assets.xcassets/AppIcon.appiconset ]; then  # the iPhone app, when present
    cp "$WORK/ios-icon.png" iOS/dotdo/Assets.xcassets/AppIcon.appiconset/icon.png
fi
rm -rf "$WORK"
echo "wrote Resources/AppIcon.icns and docs/logo.png"
