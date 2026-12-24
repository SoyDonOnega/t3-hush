#!/bin/bash
# Puts this interface, already built, on a Mac with T3 Code, with its shortcuts, settings and theme.
#   install.sh             installs it, and leaves a small task that keeps the interface up to date
#   install.sh --settings  also puts the shortcuts and settings again
#   install.sh --undo      takes the task out and gives back the shortcuts and settings there were
#   install.sh --auto      what the task runs, once a day and when T3 Code changes version
# It never touches threads, projects, accounts or permissions, and T3 Code itself stays as it is.
set -uo pipefail

main() {
  REPO="SoyDonOnega/t3-adhd-approach"
  DATA="$(printenv T3CODE_HOME || echo "$HOME/.t3")/userdata"
  DIR="$HOME/.t3/frontends/adhd-approach"
  BACKUP="$DIR/backup"
  FILES="keybindings.json settings.json client-settings.json"
  # What each person chooses: the model, and what the agent may do without asking.
  SKIP="defaultModelSelection defaultRuntimeMode"
  TASK="com.t3-adhd-approach.update"
  PLIST="$HOME/Library/LaunchAgents/$TASK.plist"
  export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"
  stop() { echo "$1" >&2; exit 1; }

  [ "$(uname)" = Darwin ] || stop "This installer is only for macOS."
  APP="$(printenv T3_APP)"
  for a in "/Applications/T3 Code (Beta).app" "/Applications/T3 Code.app" "$HOME/Applications/T3 Code (Beta).app" "$HOME/Applications/T3 Code.app"; do
    [ -z "$APP" ] && [ -d "$a" ] && APP="$a"
  done
  [ -n "$APP" ] || stop "T3 Code is not installed. Get it from https://t3.codes, open it once and run this again."
  is_open() { ps -axww -o command= | grep -F "$APP/Contents/" | grep -vqF "grep -F"; }

  mode="$1"
  case "$mode" in "" | --settings) ;; --auto) auto ;; --undo) undo; return ;; *) stop "Use it with nothing, --settings or --undo." ;; esac

  v=$(defaults read "$APP/Contents/Info" CFBundleShortVersionString 2>/dev/null) || stop "Could not read the version of T3 Code."
  [ -d "$DATA" ] || stop "Open T3 Code once, close it and run this again."
  settings=""
  { [ ! -d "$BACKUP" ] || [ "$mode" = --settings ]; } && settings=yes
  [ -n "$settings" ] && is_open && stop "Close T3 Code first (Cmd+Q) and run this again. Nothing has changed."

  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  if ! get interface; then
    [ "$mode" = --auto ] && missing
  elif [ -z "$settings" ] && [ "$v $(cat "$TMP/interface")" = "$(cat "$DIR/version" 2>/dev/null)" ] && [ -f "$DIR/web/index.html" ]; then
    keep
    echo "Up to date (T3 Code $v)."
    return
  fi
  echo "Getting the interface for T3 Code $v..."
  get adhd-approach.tar.gz && get adhd-approach.tar.gz.sha256 ||
    stop "There is no interface for T3 Code $v yet, or no access to it. Nothing has changed.
While the repository is private you need an invitation and the GitHub CLI: gh auth login"
  (cd "$TMP" && shasum -a 256 -c adhd-approach.tar.gz.sha256 >/dev/null 2>&1) || stop "The download is damaged. Nothing has changed, run this again."
  mkdir "$TMP/new"
  tar -xzf "$TMP/adhd-approach.tar.gz" -C "$TMP/new" && [ -f "$TMP/new/web/index.html" ] || stop "The download is not complete. Nothing has changed."

  mkdir -p "$DIR"
  if [ -n "$settings" ]; then
    # The first copy is the one that counts: a later one would hold these settings already.
    if [ ! -d "$BACKUP" ]; then
      mkdir -p "$TMP/backup/themes"
      for f in $FILES; do [ ! -f "$DATA/$f" ] || cp -p "$DATA/$f" "$TMP/backup/" || stop "Could not copy your settings. Nothing has changed."; done
      for f in "$TMP/new/settings/themes"/*.json; do [ ! -f "$DATA/themes/$(basename "$f")" ] || cp -p "$DATA/themes/$(basename "$f")" "$TMP/backup/themes/"; done
      mv "$TMP/backup" "$BACKUP" || stop "Could not copy your settings. Nothing has changed."
    fi
    # Everything is worked out before the first file changes.
    for f in settings.json client-settings.json; do
      json put "$TMP/new/settings/$f" "$DATA/$f" "" "$TMP/$f" || stop "Could not read your $f. Nothing has changed."
    done
    mkdir -p "$DATA/themes"
    cp "$TMP/new/settings/themes"/*.json "$DATA/themes/" &&
      cp "$TMP/new/settings/keybindings.json" "$DATA/keybindings.json" &&
      cat "$TMP/settings.json" > "$DATA/settings.json" &&
      cat "$TMP/client-settings.json" > "$DATA/client-settings.json" || stop "Could not write the settings. Run: $DIR/install.sh --undo"
    rm -rf "$DIR/settings"
    cp -R "$TMP/new/settings" "$DIR/settings"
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
    echo "Updated. Press Cmd+R in T3 Code to see it."
    [ "$mode" = --auto ] && is_open && tell "The interface has been updated. Press Cmd+R to see it."
    return 0
  else
    [ -t 1 ] && printf %s "$DIR/web" | pbcopy
    cat <<END

Ready. One step is left, and only you can do it:
  1. Open T3 Code and choose View > Use Custom Frontend...
  2. Paste this folder (it is already copied): $DIR/web
  3. Choose Trust and Use.

Shortcuts: Cmd+, and then Shortcuts. If Option+Space opens another app, change it there.
It keeps itself up to date from now on, once a day and when T3 Code updates.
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

# The task that runs install.sh --auto. Written again only when it changes.
keep() {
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

get() {
  curl -fsSL --retry 2 "https://github.com/$REPO/releases/download/v$v/$1" -o "$TMP/$1" 2>/dev/null ||
    gh release download "v$v" -R "$REPO" -p "$1" -D "$TMP" --clobber 2>/dev/null
}

undo() {
  [ -d "$BACKUP" ] || stop "There is nothing to undo."
  is_open && stop "Close T3 Code first (Cmd+Q) and run this again. Nothing has changed."
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  for f in settings.json client-settings.json; do
    json back "$DIR/settings/$f" "$DATA/$f" "$BACKUP/$f" "$TMP/$f" || stop "Could not read your $f. Nothing has changed."
  done
  for f in settings.json client-settings.json; do cat "$TMP/$f" > "$DATA/$f"; done
  if [ -f "$BACKUP/keybindings.json" ]; then cp "$BACKUP/keybindings.json" "$DATA/keybindings.json"; else rm -f "$DATA/keybindings.json"; fi
  for f in "$DIR/settings/themes"/*.json; do
    n=$(basename "$f")
    if [ -f "$BACKUP/themes/$n" ]; then cp "$BACKUP/themes/$n" "$DATA/themes/$n"; else rm -f "$DATA/themes/$n"; fi
  done
  launchctl bootout "gui/$(id -u)/$TASK" 2>/dev/null
  rm -f "$PLIST" "$DIR/version"
  rm -rf "$BACKUP" "$DIR/settings"
  echo "Your shortcuts and settings are back, and it no longer updates itself."
  grep -qsF "$DIR/web" "$DATA/desktop-settings.json" && echo "Now open T3 Code and choose View > Restore Bundled Frontend."
  echo "After that you can delete $DIR"
}

# json put:  their file with ours on top. json back: without ours, except what they changed since.
json() {
  osascript -l JavaScript - "$1" "$2" "$3" "$4" "$5" $SKIP >/dev/null 2>&1 <<'JS'
ObjC.import("Foundation");
function read(path) {
  if (!path || !$.NSFileManager.defaultManager.fileExistsAtPath(path)) return {};
  const text = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
  return JSON.parse(ObjC.unwrap(text));
}
function run([mode, ours, theirs, before, out, ...skip]) {
  const mine = read(ours), now = read(theirs), old = read(before);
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
