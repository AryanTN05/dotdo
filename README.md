# dotdo

A small black-and-white to-do app in the macOS menu bar, in the style of Nothing's dot-matrix UI. Click its icon and a panel drops down with your projects, their tasks and a few stats. Everything stays on this Mac, in one log file that records when each project and task was added, completed or changed.

```
menu bar:  ⁙ 1/4        ← dot-grid icon and today's done/total
              │
   ╭──────────▼──────────────────────────╮
   │ OVERVIEW  DUPLEX  FALCON          ≡ │
   │ WED 2 DEC                      1/4  │
   │ + NEW PROJECT                  ADD  │
   │ DUPLEX ············●●●●●○○○○  1/3   │
   ╰─────────────────────────────────────╯
```

## Use

| Do this | To get this |
|---|---|
| Click the icon | Open the drop-down; click again, press Esc or click outside to close |
| Type in **+ NEW PROJECT**, Return or ADD | A new project; its tab opens |
| Click a project or its tab | Its tasks |
| Type in **+ ADD TASK**, Return or ADD | A new task (the cursor stays for the next one) |
| Click a circle | Mark it done; it moves to **COMPLETED** at the bottom (click that to show or hide) |
| Hover a task: `!` | Mark as priority: it goes to the top, with a bar and bold title |
| Hover a task: `+` | Add a subtask under it (one level). Subtasks have their own circles |
| Hover a task: trash | Delete it and its subtasks |
| Double-click a name, or right-click | Rename |
| Project ⓘ menu or right-click a project | Rename, Archive, Delete Project… (asks first) |
| ≡ at the top right | Reveal Log in Finder, Reload Log ⌘R, About, Quit ⌘Q |
| Esc | Close a field, then go back a level, then close |

**Counts** like `1/4` count main tasks for today: open ones plus those completed today. Subtasks show their own progress on their task (`1/3`).

**Problems are loud:** if the log has a bad line or a save fails, a red line appears in the drop-down and ` !` next to the menu bar count. Click the line for the details. A failed save keeps what you typed. Errors also go to `~/Library/Logs/dotdo.log`.

## Data

`~/Library/Application Support/dotdo/events.jsonl` holds one JSON object per line. Lines are only ever added, never rewritten:

```
{"ts":"2026-11-26T09:12:03+05:30","ev":"project.add","id":"p-00c37a7d7a","name":"Duplex"}
{"ts":"2026-11-26T09:12:40+05:30","ev":"task.add","id":"t-ecd8cf3c26","project":"p-00c37a7d7a","title":"Fix VAD timeout"}
{"ts":"2026-11-26T14:32:10+05:30","ev":"task.done","id":"t-ecd8cf3c26"}
```

Events: `project.add`, `project.rename`, `project.archive`, `project.delete`, `task.add` (with `"parent"` for a subtask), `task.rename`, `task.done`, `task.undo`, `task.flag` / `task.unflag` (priority), `task.delete`. The app rebuilds its state from this file at launch. Deleting a task or project removes it from the app; its lines stay in the log.

You can query it directly, for example to list everything completed in November:

```
grep '"task.done"' ~/Library/Application\ Support/dotdo/events.jsonl | grep '"2026-11-'
```

If you edit the file by hand, choose **Reload Log** afterwards. A line the app can't read is skipped and reported; the app never rewrites or deletes lines.

## Install

Only the Command Line Tools are needed, not Xcode. You need macOS 14 or later.

```
scripts/install.sh     # builds, copies to ~/Applications/dotdo.app, starts now and at login
scripts/uninstall.sh   # removes the app and login item; keeps your data
```

## Develop

```
scripts/test.sh        # unit tests for the log, state, stats, store and geometry (Swift Testing)
scripts/selftest.sh    # runs the real app against a temp folder: opens the drop-down from its icon, types
                       # projects, tasks and subtasks, checks sizes, Esc and the log; captures to build/selftest/
scripts/build.sh       # build/release/dotdo.app (scripts/build.sh debug for a debug build)
```

Layout: `Sources/DotdoCore` holds the log, state, stats and store, with no UI and full tests. `Sources/dotdo` holds the menu bar icon, the drop-down panel and its SwiftUI views. The self-test is compiled into debug builds only. The self-test briefly shows a test icon and panel on screen.

## Design

- **Colour:** monochrome only. Red appears only for problems.
- **Fonts:**
  - [Doto](https://github.com/oliverlalan/Doto) for the dot-matrix date, counts and project titles, used in capitals at 22pt or larger. Smaller than that, the dots merge.
  - [Geist Mono](https://github.com/vercel/geist-font) for uppercase labels.
  - [Geist](https://github.com/vercel/geist-font) for task text.
  - All three use the SIL Open Font License; the license texts are in `Resources/Fonts/`.
  - Nothing's own NDot font is licensed only for Nothing brand material, so it is not used.
- **Window:** a borderless panel under the menu bar icon, on every Space and over full-screen apps. It takes the keyboard while open (so typing reaches its fields) and gives it back to your previous app when it closes. When a page is taller than the screen, the page scrolls and the tabs stay put.
