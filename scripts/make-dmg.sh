#!/bin/bash
# Builds build/dotdo.dmg: the release app plus an Applications shortcut, to drag it in.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$(scripts/build.sh release | tail -1)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/dotdo.app"
ln -s /Applications "$STAGE/Applications"
rm -f build/dotdo.dmg
hdiutil create -volname dotdo -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov build/dotdo.dmg >/dev/null
echo build/dotdo.dmg
