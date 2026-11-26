#!/bin/bash
# Runs the debug app against a throwaway data folder. It clicks, types and drags inside its own
# window, checks every step, saves window captures to build/selftest/, and exits non-zero on failure.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$(scripts/build.sh debug | tail -1)"
OUT="$PWD/build/selftest"
HOME_DIR="$(mktemp -d)"
rm -rf "$OUT"
DOTDO_HOME="$HOME_DIR" DOTDO_SELFTEST="$OUT" "$APP/Contents/MacOS/dotdo"
echo "log written by the test:"
cat "$HOME_DIR/events.jsonl"
rm -rf "$HOME_DIR"
