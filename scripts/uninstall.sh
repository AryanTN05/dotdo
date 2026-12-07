#!/bin/bash
# Removes the app and its login item. Keeps your data (the event log) on purpose.
set -euo pipefail
LABEL=local.dotdo
DOMAIN="gui/$(id -u)"
APP="$HOME/Applications/dotdo.app"
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; then launchctl bootout "$DOMAIN/$LABEL"; fi
# Stop every running copy (also one opened from build/): the data folder allows one at a time,
# so a leftover copy would make the new one exit at launch.
pkill -x dotdo || true  # exit 1 just means none was running
for _ in $(seq 1 25); do pgrep -x dotdo >/dev/null || break; sleep 0.2; done
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
rm -rf "$APP"
echo "Removed dotdo. Your data is kept in iCloud Drive/dotdo/ (or $HOME/Library/Application Support/dotdo/ without iCloud Drive)"
