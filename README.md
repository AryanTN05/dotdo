# dotdo

A small black-and-white to-do app for the macOS menu bar, in the style of Nothing's dot-matrix UI. Projects, tasks, subtasks and priority, all kept on your Mac in one log file.

## Set up on your Mac

> **Using an AI agent** (Claude Code, Codex, Cursor…)? Give it [`AGENT_SETUP.md`](AGENT_SETUP.md). It does every step below for you.

**You need:** macOS 14 or later, and Apple's Command Line Tools (Xcode is not needed).

```bash
xcode-select --install                          # Command Line Tools, if you don't have them
git clone https://github.com/AryanTN05/dotdo.git
cd dotdo
scripts/install.sh                              # builds, copies to ~/Applications, starts now and at login
```

The dot-grid icon appears in the menu bar. Click it to start.

| To | Run |
|---|---|
| Update after `git pull` | `scripts/install.sh` |
| Remove the app (keeps your data) | `scripts/uninstall.sh` |

**Your data** stays in `~/Library/Application Support/dotdo/events.jsonl`, one line per change (added, completed, renamed, deleted…). Errors go to `~/Library/Logs/dotdo.log`.

## How to use it

### Overview

![Overview: menu bar icon, tabs, settings, new project, projects, stats and chart](docs/overview.png)

### A project

![A project: menu, add task, priority, complete, hover actions, subtasks, Completed](docs/project.png)

- **Delete a project:** the ⋯ menu or right-click it → **Delete Project…**. It asks first, then removes the project and its tasks.
- **Rename:** double-click a project or task name, or use right-click → **Rename**.
- **Keyboard:** Return adds; Esc closes a field, then goes back, then closes the drop-down. ⌘R reloads the log; ⌘Q quits.

## Develop

```bash
scripts/test.sh        # unit tests
scripts/selftest.sh    # drives the real app against a temp folder, then prints PASS/FAIL and memory
scripts/make-docs.sh   # rebuilds the screenshots above from sample data
```

Fonts: Doto, Geist and Geist Mono, under the SIL Open Font License (`Resources/Fonts/`).
