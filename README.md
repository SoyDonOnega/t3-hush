# t3-adhd-approach

A custom frontend for [T3 Code](https://github.com/pingdotgg/t3code): the normal interface with less around it and more shortcuts, so that jumping between threads costs less. T3 Code itself is not modified.

This is an unofficial project. It is not affiliated with or endorsed by T3 Tools, Inc.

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

You need T3 Code, Git, Node.js and Python 3.

```sh
git clone https://github.com/SoyDonOnega/t3-adhd-approach.git
cd t3-adhd-approach
./build.sh
```

Then in T3 Code choose **View → Use Custom Frontend…**, paste the full path of the `web` folder and choose **Trust and Use**. To go back, choose **View → Restore Bundled Frontend**.

After T3 Code updates, run `git pull && ./build.sh` again. The update button in the sidebar is hidden, because a new version can stop fitting this interface: T3 Code still updates from **Settings → About**.

## The shortcuts and settings

`settings/` has the shortcuts, the settings and the theme this interface is used with. Several shortcuts in the table need them. To use them, close T3 Code, keep a copy of your own `~/.t3/userdata`, copy the files of `settings/` over it and open T3 Code again. They replace yours.

## What is inside

| File | What it is |
|---|---|
| `patches/interface.patch` | The changes to T3 Code (web only) |
| `settings/` | The shortcuts, settings and theme it is used with |
| `tests/` | Tries the built interface in a hidden browser with a throwaway T3 Code. It uses no model |
| `build.sh` | Downloads the T3 Code source for your version, applies the patch and builds |
| `upstream.json` | The T3 Code version the patch was made for |
| `watch.sh` | Reports when T3 Code publishes a new version |

New upstream code never comes in on its own: it is reviewed first and then the patch is updated.

## Trying a change

`tests/run.sh <web folder> <T3 Code source with its dependencies>` presses every shortcut of the table once and says what broke. It needs Google Chrome. With `T3_SHOTS=<folder>` it keeps a picture of each failure. `T3_VERSION=<version> ./build.sh` builds for another T3 Code and runs it.

## Licences

MIT. The licence of T3 Code is in `licenses/`.
