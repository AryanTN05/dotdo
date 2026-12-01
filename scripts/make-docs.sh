#!/bin/bash
# Rebuilds the README screenshots in docs/ from sample data (never your real log).
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$(scripts/build.sh debug | tail -1)"
HOME_DIR="$(mktemp -d)"
DOTDO_HOME="$HOME_DIR" DOTDO_DOCS="$PWD/docs" "$APP/Contents/MacOS/dotdo"
rm -rf "$HOME_DIR"
