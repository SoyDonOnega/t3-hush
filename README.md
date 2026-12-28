<h1><img src="docs/logo.svg" alt="" width="40" height="40" align="top"> T3 Hush</h1>

**Shh! Lights out. Work on.** A quieter [T3 Code](https://github.com/pingdotgg/t3code) that you drive from the keyboard.

▶ The 67-second tour. It starts muted: turn the sound on in the player.

https://github.com/user-attachments/assets/65101c55-c8b5-4b07-af10-e6cc6cd0ac1e

- **Less on the screen.** One line per thread, a message box without a box and no window of details next to the chat. What you do not need now is one key away.
- **Threads without the mouse.** Tab to choose, Enter to write, Option+Space for a new one. See [Moving between threads](#moving-between-threads).
- **Done, or not now.** Ctrl+Space settles a thread, Ctrl+Z brings it back and Ctrl+Option+Space snoozes it until its time.
- **A key for everything else.** Model, files, issues, pull requests, usage, panels and terminal. See [Shortcuts](#shortcuts).
- **One command in, one command out.** It keeps your own settings safe, updates itself and gives everything back. See [Install](#install).

![T3 Hush with a thread open. On the left, the threads of three projects, one line each, with a white bar beside the open one. On the right, the answer of the agent and an empty line to write on, with the model under it](docs/after.jpg)

*Hush* is what you say to a room so that you can think. It is made with ADHD in mind: what asks for your attention without needing it is gone.

Version 0.1.0, for T3 Code 0.1.18 on macOS. This is an unofficial project. It is not affiliated with or endorsed by T3 Tools, Inc.

## Before and after

The same sample threads, in the same T3 Code and with the same black theme:

| T3 Code as it comes | With T3 Hush |
|---|---|
| ![T3 Code as it comes: three lines per thread, a window of details at the top right and a message box with a border, a hint and four buttons](docs/before.jpg) | ![The same thread with T3 Hush: one line per thread, no window of details and a bare line to write on](docs/after.jpg) |

T3 Hush is a [custom frontend](https://github.com/pingdotgg/t3code): it changes what you see, not T3 Code itself. Your threads, projects, accounts, model and permissions stay as they are.

## What it does

### Moving between threads

Press Tab and the bar of the open thread turns into an arrow. Move it with the arrow keys, press Enter and you are writing in that thread. Up from the first row takes you to the search. Tab or Esc goes back to the message box without changing anything.

![Choosing a thread: the bar has turned into an arrow, next to a thread of another project](docs/choose.jpg)

Option+Space opens a new thread in the same project, ready to write. With Shift you choose the project first.

### Done, or not now

Ctrl+Space settles the thread and takes it out of the list. Too soon? Ctrl+Z brings back the last one, and again the one before.

Ctrl+Option+Space snoozes it: the arrow keys choose when it comes back.

![The snooze menu under the name of the thread: in 1 hour, in 3 hours, this evening, tomorrow, next week, indefinitely or a time of your own](docs/snooze.jpg)

### The chat

The work of the agent is one line. The time under each answer opens the steps. When the message box is empty, Space accepts the prompt that T3 Code suggests.

### Notes

Cmd+Shift+B opens a card with two notes: one for the thread and one for the whole project. Press Enter and write; they save themselves. They are plain Markdown files in `~/.t3/worktrees/.notes`, outside your projects, so they never end up in Git and the agent does not see them.

## Shortcuts

| Keys | Does |
|---|---|
| `Tab` | chooses a thread: arrow keys to move, `Enter` to open it, `Delete` to settle it. `Option+Tab` does the same from a terminal |
| `Option+Space` | new thread in this project |
| `Option+Shift+Space` | new thread, choosing the project |
| `Option+Shift+N` | new thread without a project |
| `Ctrl+Space` | settles the thread |
| `Ctrl+Z` | brings back the last thread you settled |
| `Ctrl+Option+Space` | snoozes the thread or wakes it |
| `Cmd+E` | searches the threads |
| `Cmd+J` | filters the threads |
| `Cmd+N` | attaches files |
| `Cmd+M` | chooses the model and the effort |
| `Cmd+I` | issues |
| `Cmd+Y` | pull requests |
| `Cmd+U` | usage |
| `Cmd+Option+R` | scheduled tasks |
| `Cmd+Shift+L` | sidebar |
| `Cmd+Shift+P` | right panel |
| `Cmd+Shift+B` | your notes, tasks, context, skills and instructions |
| `Cmd+Shift+.` | terminal |

The full list is in **Settings → Shortcuts**, with a search:

![The page of shortcuts in the settings: a search on top and every action with its key](docs/shortcuts.jpg)

If another app already uses Option+Space, change it there.

## Install

You need a Mac with [T3 Code](https://t3.codes), opened once. Close it and run:

```bash
curl -fsSL https://raw.githubusercontent.com/SoyDonOnega/t3-hush/main/install.sh | bash
```

Then, in T3 Code:

1. Choose **View → Use Custom Frontend…**
2. Paste the folder the installer gives you.
3. Choose **Trust and Use**.

**Only install it if you trust this repository.** A custom frontend can read your conversations, access your connected environments and run commands with your permissions, and so can its later updates. The check of the download finds damage, not a change made by someone with access to this account.

### Your settings stay safe

The installer keeps a copy of your shortcuts and settings before it puts these. Your shortcuts are replaced, except the ones of your own scripts. If there is no interface for your version of T3 Code yet, it changes nothing.

### Updates

It keeps itself up to date: a small macOS task looks once a day, and when T3 Code changes version, and replaces the interface and this installer, never your shortcuts or settings. It waits until T3 Code is closed, unless T3 Code itself has changed. If there is no interface for a new T3 Code yet, it tells you once. To decide each update yourself, install it with `bash -s -- --manual` in place of `bash`.

T3 Code updates itself as always. Its button in the sidebar shows only once the interface for the new version is out, so use that one: press it and the interface follows by itself. **Settings → About** offers the update sooner, before the interface may be ready. Providers and servers update from **Settings → Providers** and **Environments**.

### Later on

| Command | Does |
|---|---|
| `~/.t3/frontends/t3-hush/install.sh` | updates the interface now |
| `~/.t3/frontends/t3-hush/install.sh --settings` | also puts the shortcuts and settings again. The shortcuts you had are kept in `keybindings.last.json` |
| `~/.t3/frontends/t3-hush/install.sh --manual` | stops the automatic updates |
| `~/.t3/frontends/t3-hush/install.sh --undo` | takes the task out and gives you back what you had. Then choose **View → Restore Bundled Frontend** |

## Build it yourself

With Git, Node.js and Python 3, clone the repository and run `./build.sh`. The result is in `web`.

| File | What it is |
|---|---|
| `patches/interface.patch` | The changes to T3 Code (web only) |
| `settings/` | The shortcuts, settings and theme it is used with |
| `tests/` | Tries the built interface in a hidden browser with a throwaway T3 Code. It uses no model |
| `install.sh` | Installs the interface already built, updates it or takes it out |
| `release.sh` | Publishes what `install.sh` downloads |
| `.github/workflows/build.yml` | Builds, tries and publishes it for each new T3 Code |
| `build.sh` | Downloads the T3 Code source for your version, applies the patch and builds |
| `upstream.json` | The version of this interface and the T3 Code version the patch was made for |
| `docs/` | The logo, the pictures and the video |

GitHub looks for a new stable T3 Code every three hours, applies the patch to it, builds it and runs the tests. If everything passes, it is published by itself, with nobody looking at it first. If something fails, nothing is published and the button waits until the patch is adapted. After two failures with the same files it stops trying until something changes. The [builds](https://github.com/SoyDonOnega/t3-hush/actions/workflows/build.yml) are public.

## Tests

`tests/run.sh <web folder> <T3 Code source with its dependencies>` presses the main shortcuts and says what broke. It needs Google Chrome. With `T3_SHOTS=<folder>` it keeps a picture of each failure. `T3_VERSION=<version> ./build.sh` builds for another T3 Code and runs it.

## Known limits

- Only for macOS.
- Each version of T3 Code needs its own build of this interface. Until it is out, T3 Code may look wrong after an update: **View → Restore Bundled Frontend** gives you the normal one.

## License

MIT. The license of T3 Code is in `licenses/`.
