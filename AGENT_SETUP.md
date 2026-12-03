# dotdo setup: instructions for an AI agent

You are installing **dotdo**, a menu bar to-do app for macOS, for the user. Do every step yourself and run the commands in their terminal. Ask the user only where a step says so. If a step fails twice, stop and show the user the exact error.

1. **Check macOS:** `sw_vers -productVersion` must be 14 or higher. If it's lower, stop and tell the user that dotdo needs macOS 14 or later.
2. **Command Line Tools:** run `xcode-select -p`. If it fails, run `xcode-select --install`, ask the user to click **Install** in the dialog, and wait until `xcode-select -p` succeeds. Xcode itself is not needed.
3. **Get the code:**
   - If you are already inside a `dotdo` folder, run `git pull`.
   - If not, run `git clone https://github.com/AryanTN05/dotdo.git ~/dotdo && cd ~/dotdo`.
   - If the clone is refused (the repo can be private), tell the user they need access from the repo owner, or need to sign in with `gh auth login`, then retry.
4. **Install:** `scripts/install.sh`. It builds dotdo (1–2 minutes), copies it to `~/Applications`, and starts it now and at every login. If macOS shows "Background Items Added", tell the user it's dotdo's login item and is expected.
5. **Check it works:**
   - `pgrep -x dotdo` must print a number.
   - Ask the user to confirm they see a ✓. (check and dot) icon with a count, like `0/0`, in the menu bar.
   - If either fails, show the last lines of `~/Library/Logs/dotdo.log`.
6. **Hand over:** tell the user to click the icon, type a project name and press Return, then add tasks. The README has a picture guide.

**Rules**
- Don't change the code.
- Never delete `iCloud Drive/dotdo/` (`~/Library/Mobile Documents/com~apple~CloudDocs/dotdo/`) or `~/Library/Application Support/dotdo/`: they hold the user's tasks.
- **Update:** `git pull && scripts/install.sh`
- **Remove:** `scripts/uninstall.sh`. It keeps the user's tasks.
