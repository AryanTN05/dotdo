#!/bin/bash
# Builds a release copy, installs it to ~/Applications, and starts it now and at every login.
# Your data is never touched: it lives in iCloud Drive/dotdo/ (or ~/Library/Application Support/dotdo/
# without iCloud Drive).
set -euo pipefail
cd "$(dirname "$0")/.."
LABEL=local.dotdo
DOMAIN="gui/$(id -u)"
APP="$HOME/Applications/dotdo.app"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/dotdo.log"

BUILT="$(scripts/build.sh release | tail -1)"

# Stop the running copy so the new build is the one that starts.
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; then launchctl bootout "$DOMAIN/$LABEL"; fi
# Stop every running copy (also one opened from build/): the data folder allows one at a time,
# so a leftover copy would make the new one exit at launch.
pkill -x dotdo || true  # exit 1 just means none was running
for _ in $(seq 1 25); do pgrep -x dotdo >/dev/null || break; sleep 0.2; done

mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
rm -rf "$APP"
cp -R "$BUILT" "$APP"
rm -rf "$BUILT"  # keep one copy of the app on this Mac: the installed one

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/dotdo</string></array>
    <key>RunAtLoad</key><true/>
    <!-- Restart after a crash, but not after Quit (a clean exit). -->
    <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
    <key>ProcessType</key><string>Interactive</string>
    <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
EOF
launchctl bootstrap "$DOMAIN" "$PLIST"

for _ in $(seq 1 25); do
    pgrep -f "$APP/Contents/MacOS/dotdo" >/dev/null && break
    sleep 0.2
done
if ! pgrep -f "$APP/Contents/MacOS/dotdo" >/dev/null; then
    echo "dotdo did not start. Check $LOG" >&2
    exit 1
fi
echo "dotdo is running from $APP and starts at login."
if [ -d "$HOME/Library/Mobile Documents/com~apple~CloudDocs" ]; then
    echo "Data: iCloud Drive/dotdo/events.jsonl (synced through iCloud Drive)   Errors: $LOG"
else
    echo "Data: $HOME/Library/Application Support/dotdo/events.jsonl   Errors: $LOG"
fi
