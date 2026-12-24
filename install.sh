#!/bin/bash
# Puts this interface, already built, on a Mac with T3 Code, with its shortcuts, settings and theme.
#   install.sh             installs it, and leaves a small task that keeps the interface up to date
#   install.sh --settings  also puts the shortcuts and settings again
#   install.sh --manual    installs or updates it without that task
#   install.sh --undo      takes the task out and gives back the shortcuts and settings there were
#   install.sh --auto      what the task runs, once a day and when T3 Code changes version
# It never touches threads, projects, accounts or permissions, and T3 Code itself stays as it is.
set -uo pipefail

main() {
  REPO="SoyDonOnega/t3-hush"
  DATA="$(printenv T3CODE_HOME || echo "$HOME/.t3")/userdata"
  DIR="$HOME/.t3/frontends/t3-hush"
  BACKUP="$DIR/backup"
  FILES="keybindings.json settings.json client-settings.json"
  # What each person chooses: the model, and what the agent may do without asking.
  SKIP="defaultModelSelection defaultRuntimeMode"
  TASK="com.t3-hush.update"
  PLIST="$HOME/Library/LaunchAgents/$TASK.plist"
  export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"
  stop() { echo "$1" >&2; exit 1; }

  [ "$(uname)" = Darwin ] || stop "This installer is only for macOS."
  APP="$(printenv T3_APP)"
  for a in "/Applications/T3 Code (Beta).app" "/Applications/T3 Code.app" "$HOME/Applications/T3 Code (Beta).app" "$HOME/Applications/T3 Code.app" "/Applications/T3 Code (Nightly).app"; do
    [ -z "$APP" ] && [ -d "$a" ] && APP="$a"
  done
  [ -n "$APP" ] || stop "T3 Code is not installed. Get it from https://t3.codes, open it once and run this again."
  is_open() { ps -axww -o command= | grep -F "$APP/Contents/" | grep -vqF "grep -F"; }

  [ ! -d "$DIR/.git" ] || stop "$DIR holds the source of this interface. Use build.sh there."

  mode="$1"
  case "$mode" in "" | --settings | --manual) ;; --auto) auto ;; --undo) undo; return ;; *) stop "Use it with nothing, --settings, --manual or --undo." ;; esac

  v=$(defaults read "$APP/Contents/Info" CFBundleShortVersionString 2>/dev/null) || stop "Could not read the version of T3 Code."
  [ -d "$DATA" ] || stop "Open T3 Code once, close it and run this again."
  settings=""
  { [ ! -f "$BACKUP/done" ] || [ "$mode" = --settings ]; } && settings=yes
  [ -n "$settings" ] && is_open && stop "Close T3 Code first (Cmd+Q) and run this again. Nothing has changed."

  TMP=$(mktemp -d) || stop "There is no room to work. Nothing has changed."
  trap 'rm -rf "$TMP"' EXIT
  [ "$mode" = --manual ] && mkdir -p "$DIR" && touch "$DIR/manual"
  if ! get interface; then
    [ "$mode" = --auto ] && missing
  elif [ -z "$settings" ] && [ "$v $(cat "$TMP/interface")" = "$(cat "$DIR/version" 2>/dev/null)" ] && [ -f "$DIR/web/index.html" ]; then
    keep
    echo "Up to date (T3 Code $v)."
    return
  elif [ "$mode" = --auto ] && [ "$v" = "$(cut -d' ' -f1 "$DIR/version")" ] && is_open; then
    # New files reload the window. With the same T3 Code there is no hurry, so not while it is in use.
    while is_open && [ "$v" = "$(defaults read "$APP/Contents/Info" CFBundleShortVersionString 2>/dev/null)" ]; do sleep 20; done
    rm -rf "$TMP"
    exec /bin/bash "$DIR/install.sh" --auto
  fi
  echo "Getting the interface for T3 Code $v..."
  get tar.gz && get tar.gz.sha256 ||
    stop "There is no interface for T3 Code $v yet, or no access to it. Nothing has changed.
While the repository is private you need an invitation and the GitHub CLI: gh auth login"
  (cd "$TMP" && shasum -a 256 -c tar.gz.sha256 >/dev/null 2>&1) || stop "The download is damaged. Nothing has changed, run this again."
  mkdir "$TMP/new"
  tar -xzf "$TMP/tar.gz" -C "$TMP/new" && [ -f "$TMP/new/web/index.html" ] || stop "The download is not complete. Nothing has changed."

  mkdir -p "$DIR"
  if [ -n "$settings" ]; then
    # Everything is worked out before the first file changes.
    for f in $FILES; do
      json put "$TMP/new/settings/$f" "$DATA/$f" "" "$TMP/$f" || stop "Could not read your $f. Nothing has changed."
    done
    # The first copy is the one that counts: a later one would hold these settings already.
    if [ ! -d "$BACKUP" ]; then
      mkdir -p "$TMP/backup/themes"
      for f in $FILES; do [ ! -f "$DATA/$f" ] || cp -p "$DATA/$f" "$TMP/backup/" || stop "Could not copy your settings. Nothing has changed."; done
      for f in "$TMP/new/settings/themes"/*.json; do [ ! -f "$DATA/themes/$(basename "$f")" ] || cp -p "$DATA/themes/$(basename "$f")" "$TMP/backup/themes/"; done
      mv "$TMP/backup" "$BACKUP" || stop "Could not copy your settings. Nothing has changed."
    fi
    # What --undo needs, in place before anything of theirs changes.
    rm -rf "$DIR/settings"
    cp -R "$TMP/new/settings" "$DIR/settings" && cp "$TMP/new/install.sh" "$DIR/.install.sh" && mv "$DIR/.install.sh" "$DIR/install.sh" || stop "Could not write in $DIR. Your settings have not changed."
    last
    mkdir -p "$DATA/themes"
    for f in "$DIR/settings/themes"/*.json; do cp "$f" "$DATA/themes/.new" && mv "$DATA/themes/.new" "$DATA/themes/$(basename "$f")" || stop "Could not write the theme. Run: $DIR/install.sh --undo"; done
    for f in $FILES; do cat "$TMP/$f" > "$DATA/$f" || stop "Could not write the settings. Run: $DIR/install.sh --undo"; done
    touch "$BACKUP/done"
  fi
  mkdir -p "$DIR/web"
  # The page goes last, so it never asks for files that are not there yet.
  rsync -a --exclude index.html "$TMP/new/web/" "$DIR/web/" && cp "$TMP/new/web/index.html" "$DIR/web/index.html" || stop "Could not copy the interface. Run this again."
  # An open T3 Code can still ask for the old files; they go the next time.
  is_open || rsync -a --delete "$TMP/new/web/" "$DIR/web/"
  # Replaced in one go: this very file may be the one running.
  cp "$TMP/new/install.sh" "$DIR/.install.sh" && mv "$DIR/.install.sh" "$DIR/install.sh"
  cp "$TMP/new/LICENSE" "$DIR/"
  rm -rf "$DIR/licenses"
  cp -R "$TMP/new/licenses" "$DIR/licenses"
  echo "$v $(cat "$TMP/interface")" > "$DIR/version"
  rm -f "$DIR/told"
  keep

  if grep -qsF "$DIR/web" "$DATA/desktop-settings.json"; then
    echo "Updated. If T3 Code is open, its window reloads by itself."
  else
    copied=""
    [ -t 1 ] && printf %s "$DIR/web" | pbcopy && copied=" (it is already copied)"
    cat <<END

Ready. One step is left, and only you can do it:
  1. Open T3 Code and choose View > Use Custom Frontend...
  2. Paste this folder$copied: $DIR/web
  3. Choose Trust and Use.

Shortcuts: Cmd+, and then Shortcuts. If Option+Space opens another app, change it there.
$([ -f "$DIR/manual" ] && echo "It does not update itself. After T3 Code updates, run:  $DIR/install.sh" || echo "It keeps itself up to date from now on, once a day and when T3 Code updates.")
To go back:  $DIR/install.sh --undo
END
  fi
}

tell() { osascript -e "display notification \"$1\" with title \"T3 Code\"" >/dev/null 2>&1; }

auto() {
  [ -f "$DIR/version" ] || exit 0
  # The Mac may have just woken up, or T3 Code may still be updating.
  for _ in $(seq 30); do curl -fsI -m 5 https://github.com >/dev/null 2>&1 && break; sleep 10; done
  curl -fsI -m 5 https://github.com >/dev/null 2>&1 || exit 0
}

# Nothing for this version: said once, and only when T3 Code has moved on from the one it was made for.
missing() {
  [ "$v" != "$(cut -d' ' -f1 "$DIR/version")" ] && [ "$v" != "$(cat "$DIR/told" 2>/dev/null)" ] && {
    echo "$v" > "$DIR/told"
    tell "There is no interface for T3 Code $v yet. If something looks wrong: View > Restore Bundled Frontend."
  }
  exit 0
}

# The shortcuts as they are now, in case some were added after installing.
last() { [ ! -f "$DATA/keybindings.json" ] || cp "$DATA/keybindings.json" "$DIR/keybindings.last.json"; }

# The task that runs install.sh --auto. Written again only when it changes.
keep() {
  if [ -f "$DIR/manual" ]; then
    launchctl bootout "gui/$(id -u)/$TASK" 2>/dev/null
    rm -f "$PLIST"
    return
  fi
  new="<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">
<plist version=\"1.0\"><dict>
<key>Label</key><string>$TASK</string>
<key>ProgramArguments</key><array><string>/bin/bash</string><string>$DIR/install.sh</string><string>--auto</string></array>
<key>StartCalendarInterval</key><dict><key>Hour</key><integer>10</integer><key>Minute</key><integer>0</integer></dict>
<key>WatchPaths</key><array><string>$APP/Contents/Info.plist</string></array>
<key>ProcessType</key><string>Background</string>
</dict></plist>"
  [ "$new" = "$(cat "$PLIST" 2>/dev/null)" ] && return
  mkdir -p "$HOME/Library/LaunchAgents"
  echo "$new" > "$PLIST"
  # From the task itself it cannot be started again; the new one counts from the next login.
  [ "$mode" = --auto ] && return
  launchctl bootout "gui/$(id -u)/$TASK" 2>/dev/null
  launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null || echo "The automatic updates could not be started. Run this again after T3 Code updates."
}

# From the latest release, the file for this T3 Code.
get() {
  curl -fsSL --retry 2 "https://github.com/$REPO/releases/latest/download/for-t3-code-$v.$1" -o "$TMP/$1" 2>/dev/null ||
    gh release download -R "$REPO" -p "for-t3-code-$v.$1" -O "$TMP/$1" --clobber 2>/dev/null
}

undo() {
  [ -d "$BACKUP" ] || stop "There is nothing to undo."
  is_open && stop "Close T3 Code first (Cmd+Q) and run this again. Nothing has changed."
  [ -f "$DIR/settings/settings.json" ] || stop "Something is missing in $DIR/settings. Nothing has changed, your own files are in $BACKUP"
  TMP=$(mktemp -d) || stop "There is no room to work. Nothing has changed."
  trap 'rm -rf "$TMP"' EXIT
  for f in settings.json client-settings.json; do
    json back "$DIR/settings/$f" "$DATA/$f" "$BACKUP/$f" "$TMP/$f" || stop "Could not read your $f. Nothing has changed."
  done
  last
  for f in settings.json client-settings.json; do cat "$TMP/$f" > "$DATA/$f" || stop "Could not write your $f. Your own files are still in $BACKUP"; done
  if [ -f "$BACKUP/keybindings.json" ]; then cp "$BACKUP/keybindings.json" "$DATA/keybindings.json"; else rm -f "$DATA/keybindings.json"; fi
  for f in "$DIR/settings/themes"/*.json; do
    n=$(basename "$f")
    if [ -f "$BACKUP/themes/$n" ]; then cp "$BACKUP/themes/$n" "$DATA/themes/$n"; else rm -f "$DATA/themes/$n"; fi
  done
  launchctl bootout "gui/$(id -u)/$TASK" 2>/dev/null
  rm -f "$PLIST" "$DIR/version" "$DIR/manual"
  rm -rf "$BACKUP" "$DIR/settings"
  echo "Your shortcuts and settings are back, and it no longer updates itself."
  grep -qsF "$DIR/web" "$DATA/desktop-settings.json" && echo "Now open T3 Code and choose View > Restore Bundled Frontend."
  echo "After that you can delete $DIR"
}

# json put:  their file with ours on top; of their shortcuts, the ones of their own scripts stay. json back: without ours, except what they changed since.
json() {
  osascript -l JavaScript - "$1" "$2" "$3" "$4" "$5" $SKIP >/dev/null 2>&1 <<'JS'
ObjC.import("Foundation");
function read(path) {
  if (!path || !$.NSFileManager.defaultManager.fileExistsAtPath(path)) return {};
  const text = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
  return JSON.parse(ObjC.unwrap(text));
}
function run([mode, ours, theirs, before, out, ...skip]) {
  let mine = read(ours), now = read(theirs), old = read(before);
  if (Array.isArray(mine)) {
    const own = Array.isArray(now) ? now.filter((b) => String(b.command).startsWith("script.") && !mine.some((m) => m.key === b.key)) : [];
    now = [...own, ...mine];
    mine = {};
  }
  for (const key of Object.keys(mine)) {
    if (skip.includes(key)) continue;
    if (mode === "put") now[key] = mine[key];
    else if (JSON.stringify(now[key]) === JSON.stringify(mine[key])) {
      if (key in old) now[key] = old[key];
      else delete now[key];
    }
  }
  const done = $(JSON.stringify(now, null, 2) + "\n").writeToFileAtomicallyEncodingError(out, true, $.NSUTF8StringEncoding, null);
  if (!done) throw new Error("not written");
}
JS
}

main "$([ $# -gt 0 ] && echo "$1")"
