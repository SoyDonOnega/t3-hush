<img src="docs/logo.svg" width="96" alt="">

# t3-adhd-approach

Version 0.1.0

A custom frontend for [T3 Code](https://github.com/pingdotgg/t3code): the normal interface with less around it and more shortcuts, so that jumping between threads costs less. T3 Code itself is not modified.

This is an unofficial project. It is not affiliated with or endorsed by T3 Tools, Inc.

▶ [Watch the 67-second tour](docs/approach.mp4)

## What it adds

| Key | What it does |
|---|---|
| Tab | Selects the open thread in the list: arrow keys to move, up from the first row to the search, Enter to open it and write, Delete to settle it, Tab or Esc to go back to the message box. Option+Tab does the same from a terminal |
| Option+Space | New thread in this project. With Shift you choose the project |
| Option+Shift+N | New thread without a project |
| Ctrl+Space | Settles the thread. It only settles |
| Ctrl+Z | Reopens the last thread you settled. Press it again to go further back |
| Ctrl+Option+Space | Snoozes the open thread or wakes it |
| Cmd+E | Searches the threads |
| Cmd+J | Filters the threads |
| Space | Accepts the suggested prompt when the message box is empty |
| Cmd+N | Attaches files |
| Cmd+M | Chooses the model and the effort |
| Cmd+I | Opens the issues |
| Cmd+Y | Opens the pull requests |
| Cmd+U | Opens the usage |
| Cmd+Option+R | Opens and closes the scheduled tasks |
| Cmd+Shift+L | Sidebar |
| Cmd+Shift+P | Right panel |
| Cmd+Shift+B | Tasks, context, skills and instructions |
| Cmd+Shift+. | Terminal |

The full list is in **Settings → Shortcuts**, with a search. The chat shows the work in one line, and the time under each answer opens the steps.

A bar marks the open thread and turns into an arrow while you choose another. The details window next to the list is gone.

It also lets you use Option+Space as a shortcut and makes the highlighted row of every menu visible on a black theme.

## Install (macOS)

You need [T3 Code](https://t3.codes), opened once. Close it and run:

```sh
curl -fsSL https://raw.githubusercontent.com/SoyDonOnega/t3-adhd-approach/main/install.sh | bash
```

While this repository is private you need an invitation and the [GitHub CLI](https://cli.github.com), signed in:

```sh
gh api repos/SoyDonOnega/t3-adhd-approach/contents/install.sh -H "Accept: application/vnd.github.raw" | bash
```

It downloads the interface already built for your version of T3 Code, keeps a copy of your shortcuts and settings and puts these. Then open T3 Code, choose **View → Use Custom Frontend…**, paste the folder it gives you and choose **Trust and Use**.

**Only install it if you trust this repository.** A custom frontend can read your conversations, access your connected environments and run commands with your permissions, and so can its later updates. The check of the download finds damage, not a change made by someone with access to this account.

After that it keeps itself up to date: a small macOS task looks once a day, and when T3 Code changes version, and replaces the interface and this installer, never your shortcuts or settings. It waits until T3 Code is closed, unless T3 Code itself has changed. To decide each update yourself, install it with `bash -s -- --manual` in place of `bash`. If there is no interface for a new T3 Code yet, it tells you once.

Your shortcuts are replaced, except the ones of your own scripts. It does not change your threads, projects, accounts, model or permissions. If there is no interface for your version yet, it changes nothing.

| Command | What it does |
|---|---|
| `~/.t3/frontends/adhd-approach/install.sh` | Updates the interface now |
| `~/.t3/frontends/adhd-approach/install.sh --settings` | Also puts the shortcuts and settings again. The shortcuts you had are kept in `keybindings.last.json` |
| `~/.t3/frontends/adhd-approach/install.sh --manual` | Stops the automatic updates |
| `~/.t3/frontends/adhd-approach/install.sh --undo` | Takes the task out and gives you back what you had. Then choose **View → Restore Bundled Frontend** |

The update button in the sidebar is hidden, because a new version can stop fitting this interface: T3 Code still updates from **Settings → About**, and the providers and servers from **Settings → Providers** and **Environments**.

## Build it yourself

With Git, Node.js and Python 3, clone the repository and run `./build.sh`. The result is in `web`.

## What is inside

| File | What it is |
|---|---|
| `patches/interface.patch` | The changes to T3 Code (web only) |
| `settings/` | The shortcuts, settings and theme it is used with |
| `tests/` | Tries the built interface in a hidden browser with a throwaway T3 Code. It uses no model |
| `install.sh` | Installs the interface already built, updates it or takes it out |
| `release.sh` | Publishes what `install.sh` downloads |
| `docs/` | The logo and the video |
| `build.sh` | Downloads the T3 Code source for your version, applies the patch and builds |
| `upstream.json` | The version of this interface and the T3 Code version the patch was made for |

New upstream code never comes in on its own: it is reviewed first and then the patch is updated.

## Trying a change

`tests/run.sh <web folder> <T3 Code source with its dependencies>` presses the main shortcuts of the table and says what broke. It needs Google Chrome. With `T3_SHOTS=<folder>` it keeps a picture of each failure. `T3_VERSION=<version> ./build.sh` builds for another T3 Code and runs it.

## Licences

MIT. The licence of T3 Code is in `licenses/`.
