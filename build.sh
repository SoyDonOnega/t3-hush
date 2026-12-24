#!/bin/bash
# Builds the interface for the T3 Code installed on this Mac, from the reviewed patches in this repo.
# The result goes to ./web, or to the folder given as the first argument. With T3_VERSION it builds for
# that version instead of the installed one, checks the types, tries the result (tests/) and leaves notices to the caller.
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
notify() { say "$1"; [ -n "${T3_VERSION:-}" ] || osascript -e "display notification \"$1\" with title \"T3 Code\"" >/dev/null 2>&1; }

find "$LOCK" -maxdepth 0 -mmin +120 -exec rmdir {} \; 2>/dev/null
mkdir "$LOCK" 2>/dev/null || { say "already building"; exit 0; }
WORK=""
trap 'rmdir "$LOCK" 2>/dev/null; [ -n "$WORK" ] && rm -rf "$WORK"' EXIT

BASE=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["t3"])' "$DIR/upstream.json")
v="${T3_VERSION:-$(defaults read "$APP" CFBundleShortVersionString 2>/dev/null)}"
[ -n "$v" ] || { say "T3 not installed"; exit 0; }
key="$v $(git -C "$DIR" rev-parse HEAD:patches)"
[ "$key" = "$(cat "$STATE/version" 2>/dev/null)" ] && [ -f "$OUT/index.html" ] && { say "interface up to date ($v)"; exit 0; }
[ "$key" = "$(cat "$STATE/failed-version" 2>/dev/null)" ] && [ "$(find "$STATE/failed-version" -mtime -1)" ] && exit 0
fail() {
  echo "$key" > "$STATE/failed-version"
  echo "$1" > "$STATE/failed-reason"
  notify "This interface does not fit T3 $v ($1). Use View > Restore Bundled Frontend."
  exit 1
}
say "building interface for T3 $v"
WORK=$(mktemp -d) && [ -n "$WORK" ] || fail "download"
cd "$WORK" || exit 1
git clone -q --depth 1 --branch "v$v" https://github.com/pingdotgg/t3code src || fail "download"
cd src || exit 1
[ "v$v" = "$BASE" ] || git fetch -q --depth 1 origin tag "$BASE" || fail "download"
for p in "$DIR"/patches/*.patch; do git apply --3way --index "$p" || fail "patch does not apply: $(basename "$p")"; done
pm=$(python3 -c 'import json;print(json.load(open("package.json"))["packageManager"].split("+")[0])')
npx -y "$pm" install --frozen-lockfile --filter . --filter "@t3tools/web..." --filter "@t3tools/scripts..." --filter ./oxlint-plugin-t3code --filter "./packages/*" || fail "dependencies"
if [ -n "${T3_VERSION:-}" ]; then
  git diff --cached --name-only --diff-filter=d -- 'apps/web/src/*.ts' 'apps/web/src/*.tsx' 'packages/*.ts' 'packages/*.tsx' ":!*.test.ts" ":!*.test.tsx" > "$WORK/changed"
  PATH="$WORK/src/node_modules/.bin:$PATH" xargs effect-tsgo vp check --no-fmt --no-lint < "$WORK/changed" || fail "the code changed underneath"
fi
(cd apps/web && PATH="$WORK/src/node_modules/.bin:$PATH" T3CODE_WEB_SOURCEMAP=0 vp build) || fail "build"
[ -f apps/web/dist/index.html ] && grep -rqs 'cannot be snoozed right now' apps/web/dist/assets && grep -rqs 't3-extras:close-app-modal' apps/web/dist/assets || fail "incomplete build"
# A new T3 Code can accept the changes, build and still behave in another way: try it before using it.
if [ -n "${T3_VERSION:-}" ]; then
  for _ in 1 2; do
    bash "$DIR/tests/run.sh" "$WORK/src/apps/web/dist" "$WORK/src" "$v"
    tried=$?
    [ "$tried" = 0 ] && break
  done
  [ "$tried" = 1 ] && { cp apps/web/failures.txt "$STATE/failures.txt"; fail "broken"; }
  [ "$tried" = 0 ] || fail "not tried"
fi
mkdir -p "$OUT"
rsync -a --exclude '*.map' --exclude index.html apps/web/dist/ "$OUT/" || fail "copy"
rsync -a apps/web/dist/index.html "$OUT/index.html" || fail "copy"
rsync -a --delete --exclude '*.map' apps/web/dist/ "$OUT/"
echo "$key" > "$STATE/version"
rm -f "$STATE/failed-version" "$STATE/failed-reason" "$STATE/failures.txt"
notify "Interface built for T3 $v"
