# t3-adhd-approach

A custom frontend for [T3 Code](https://github.com/pingdotgg/t3code): the normal interface plus a canvas and a few shortcuts so that jumping between threads costs less. T3 Code itself is not modified.

This is an unofficial project. It is not affiliated with or endorsed by T3 Tools, Inc.

## What it adds

| Key | What it does |
|---|---|
| Ctrl+Option+Space | Snoozes the open thread or wakes it |
| Ctrl+Z | Reopens the last thread you settled. Press it again to go further back. The settle key only settles |
| Cmd+Option+R | Opens and closes the scheduled tasks |
| Tab | Selects the open thread in the list: arrow keys to move, Enter to open it and write, Tab or Esc to go back to the message box. Option+Tab does the same from a terminal |
| Space | Accepts the suggested prompt when the message box is empty |
| Cmd+N | Attaches files |
| Cmd+I | Opens the issues |
| Cmd+Y | Opens the pull requests |

A bar marks the open thread and turns into an arrow while you choose another. The details window next to the list is gone.

It also lets you use Option+Space as a shortcut, makes the highlighted row of every menu visible on a black theme and adds [preview-canvas](https://github.com/zqkra/preview-canvas) by [@zqkra](https://github.com/zqkra): live pages and HTML designs side by side.

## Install (macOS)

You need T3 Code, Git, Node.js and Python 3.

```sh
git clone https://github.com/SoyDonOnega/t3-adhd-approach.git
cd t3-adhd-approach
./build.sh
```

Then in T3 Code choose **View → Use Custom Frontend…**, paste the full path of the `web` folder and choose **Trust and Use**. To go back, choose **View → Restore Bundled Frontend**.

After T3 Code updates, run `git pull && ./build.sh` again.

## The shortcuts and settings

`settings/` has the shortcuts, the settings and the theme this interface is used with. Several shortcuts in the table need them. To use them, close T3 Code, keep a copy of your own `~/.t3/userdata`, copy the files of `settings/` over it and open T3 Code again. They replace yours.

## What is inside

| File | What it is |
|---|---|
| `patches/1-canvas.patch` | The canvas, adapted to the reviewed T3 Code version (web only) |
| `patches/2-atajos.patch` | The shortcuts |
| `settings/` | The shortcuts, settings and theme it is used with |
| `build.sh` | Downloads the T3 Code source for your version, applies the patches and builds |
| `upstream.json` | The exact versions the patches were reviewed against |
| `watch.sh` | Reports when the authors publish something newer |

New upstream code never comes in on its own: it is reviewed first and then the patches are updated.

## Licences

MIT. The licences of T3 Code and preview-canvas are in `licenses/`.
