#!/bin/bash
# Builds the interface for the T3 Code installed on this Mac, from the reviewed patches in this repo.
# The result goes to ./web, or to the folder given as the first argument.
set -uo pipefail
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
DIR="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$DIR/web}"
mkdir -p "$(dirname "$OUT")"
STATE="$(cd "$(dirname "$OUT")" && pwd)"
APP="/Applications/T3 Code (Beta).app/Contents/Info"
[ -f "$APP.plist" ] || APP="/Applications/T3 Code.app/Contents/Info"
LOCK="$STATE/.build-lock"
say() { echo "$(date '+%F %T') $1"; }
notify() { say "$1"; osascript -e "display notification \"$1\" with title \"T3 Code\"" >/dev/null 2>&1; }

find "$LOCK" -maxdepth 0 -mmin +120 -exec rmdir {} \; 2>/dev/null
mkdir "$LOCK" 2>/dev/null || { say "already building"; exit 0; }
WORK=""
trap 'rmdir "$LOCK" 2>/dev/null; [ -n "$WORK" ] && rm -rf "$WORK"' EXIT

BASE=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["t3"])' "$DIR/upstream.json")
v=$(defaults read "$APP" CFBundleShortVersionString 2>/dev/null) || { say "T3 not installed"; exit 0; }
key="$v $(git -C "$DIR" rev-parse HEAD:patches)"
[ "$key" = "$(cat "$STATE/version" 2>/dev/null)" ] && [ -f "$OUT/index.html" ] && { say "interface up to date ($v)"; exit 0; }
[ "$key" = "$(cat "$STATE/failed-version" 2>/dev/null)" ] && [ "$(find "$STATE/failed-version" -mtime -1)" ] && exit 0
fail() {
  echo "$key" > "$STATE/failed-version"
  notify "This interface does not fit T3 $v ($1). Use View > Restore Bundled Frontend."
  exit 1
}
say "building interface for T3 $v"
WORK=$(mktemp -d)
cd "$WORK" || exit 1
git clone -q --depth 1 --branch "v$v" https://github.com/pingdotgg/t3code src || fail "download"
cd src || exit 1
[ "v$v" = "$BASE" ] || git fetch -q --depth 1 origin tag "$BASE" || fail "download"
for p in "$DIR"/patches/*.patch; do git apply --3way --index "$p" || fail "patch does not apply: $(basename "$p")"; done
pm=$(python3 -c 'import json;print(json.load(open("package.json"))["packageManager"].split("+")[0])')
npx -y "$pm" install --frozen-lockfile --filter . --filter "@t3tools/web..." --filter "@t3tools/scripts..." --filter ./oxlint-plugin-t3code --filter "./packages/*" || fail "dependencies"
(cd apps/web && PATH="$WORK/src/node_modules/.bin:$PATH" T3CODE_WEB_SOURCEMAP=0 vp build) || fail "build"
[ -f apps/web/dist/index.html ] && grep -rqs 'Open in Canvas' apps/web/dist/assets && grep -rqs 'cannot be snoozed right now' apps/web/dist/assets && grep -rqs 't3-extras:close-app-modal' apps/web/dist/assets || fail "incomplete build"
mkdir -p "$OUT"
rsync -a --exclude '*.map' --exclude index.html apps/web/dist/ "$OUT/" || fail "copy"
rsync -a apps/web/dist/index.html "$OUT/index.html" || fail "copy"
rsync -a --delete --exclude '*.map' apps/web/dist/ "$OUT/"
echo "$key" > "$STATE/version"
rm -f "$STATE/failed-version"
notify "Interface built for T3 $v"
