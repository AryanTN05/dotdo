# dotdo

A tiny black-and-white to-do widget for macOS, in the style of Nothing's dot-matrix UI. It sits on top of your windows as a small pill. Click it to see your projects, then click a project to see its tasks. Everything stays on this Mac, in one log file that records when each project and task was added and completed.

```
╭──────────────────────────────────╮
│ ●○○○                      1/4    │   ← pill: one dot per task today, done/total
╰──────────────────────────────────╯
```

## Use

| Do this | To get this |
|---|---|
| Click the pill | Open the project list |
| Drag the pill | Move it (the position is remembered) |
| Click a project | Open its tasks |
| Type in **+ NEW PROJECT** or **+ ADD TASK**, then Return | Add it (the cursor stays for the next one) |
| Click a circle | Mark the task done; click again to undo |
| Esc, ←, or click the header | Go back one level |
| Esc on the project list, or click anywhere outside | Collapse to the pill |
| Right-click a row | Rename; Archive (project) or Delete (task) |
| Right-click the pill or a header | Reveal Log in Finder, Reload Log, Quit |

**Days:** open tasks carry over to the next day. Tasks completed today stay visible, dimmed and with their time, until midnight. After that they leave the list but remain in the log.

**Problems are loud:** if the log has a bad line or a save fails, a red dot appears on the pill and a red line appears in the panel. Hover it to read the details, or click it to open the log. Errors also go to `~/Library/Logs/dotdo.log`.

## Data

`~/Library/Application Support/dotdo/events.jsonl` holds one JSON object per line. Lines are only ever added, never rewritten:

```
{"ts":"2026-11-26T09:12:03+05:30","ev":"project.add","id":"p-00c37a7d7a","name":"Duplex"}
{"ts":"2026-11-26T09:12:40+05:30","ev":"task.add","id":"t-ecd8cf3c26","project":"p-00c37a7d7a","title":"Fix VAD timeout"}
{"ts":"2026-11-26T14:32:10+05:30","ev":"task.done","id":"t-ecd8cf3c26"}
```

Events: `project.add`, `project.rename`, `project.archive`, `task.add`, `task.rename`, `task.done`, `task.undo`, `task.delete`. The app rebuilds its state from this file at launch.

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
scripts/test.sh        # unit tests for the log, state, store and geometry (Swift Testing)
scripts/selftest.sh    # runs the real widget against a temp folder: clicks, types, ticks, drags,
                       # checks each step and the log, and saves window captures to build/selftest/
scripts/build.sh       # build/release/dotdo.app (scripts/build.sh debug for a debug build)
```

Layout: `Sources/DotdoCore` holds the log, state and store, with no UI and full tests. `Sources/dotdo` holds the panel and SwiftUI views. The self-test is compiled into debug builds only.

## Design

- **Colour:** monochrome only. Red appears only for problems.
- **Fonts:**
  - [Doto](https://github.com/oliverlalan/Doto) for the dot-matrix date, counts and project titles, used in capitals at 22pt or larger. Smaller than that, the dots merge.
  - [Geist Mono](https://github.com/vercel/geist-font) for uppercase labels.
  - [Geist](https://github.com/vercel/geist-font) for task text.
  - All three use the SIL Open Font License; the license texts are in `Resources/Fonts/`.
  - Nothing's own NDot font is licensed only for Nothing brand material, so it is not used.
- **Window:** a borderless panel that never activates the app. You keep typing in your own app until you click into a field. It floats on every Space and over full-screen apps.
