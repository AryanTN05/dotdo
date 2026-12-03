<p align="center"><img src="docs/logo.png" width="128" alt="dotdo logo"></p>

# dotdo

A small to-do app for the macOS menu bar: projects, tasks, subtasks and priority, with an Insights tab of charts and trends. Native macOS look (translucent panel, light and dark mode) in dotdo's indigo-violet colours. Projects, tasks, subtasks and priority, all kept on your Mac in one log file.

## Set up on your Mac

> **Using an AI agent** (Claude Code, Codex, Cursor…)? Give it [`AGENT_SETUP.md`](AGENT_SETUP.md). It does every step below for you.

**You need:** macOS 14 or later, and Apple's Command Line Tools (Xcode is not needed).

```bash
xcode-select --install                          # Command Line Tools, if you don't have them
git clone https://github.com/AryanTN05/dotdo.git
cd dotdo
scripts/install.sh                              # builds, copies to ~/Applications, starts now and at login
```

The ✓. icon appears in the menu bar. If you have many menu bar icons, macOS may hide it behind the notch: open dotdo from Spotlight (⌘Space, type dotdo) and the drop-down opens anyway. Click it to start.

| To | Run |
|---|---|
| Update after `git pull` | `scripts/install.sh` |
| Remove the app (keeps your data) | `scripts/uninstall.sh` |

**Your data** is one file, `iCloud Drive/dotdo/events.jsonl`, one line per change (added, completed, renamed, deleted…), so other devices can share it. Without iCloud Drive it stays in `~/Library/Application Support/dotdo/`. Errors go to `~/Library/Logs/dotdo.log`.

## How to use it

### Overview

![Overview: menu bar icon, tabs, settings, new project, projects, stats and chart](docs/overview.png)

### Insights

![Insights: this week, key numbers, activity calendar, weekday and hour charts, projects, waiting longest](docs/insights.png)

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
scripts/make-icon.sh   # renders the app icon from Sources/Shared/LogoMark.swift
```
