#!/bin/bash
# Opens the built interface in a hidden browser, with a throwaway T3 Code of that version, and tries it.
#   tests/run.sh <web folder> <T3 Code source, with its dependencies> [version]
# It uses no model: the home folder is empty, so Claude is not signed in and its address leads nowhere.
# Exit 0: everything works. Exit 1: something of the interface broke, in failures.txt beside the web
# folder. Exit 2: it could not be tried (no network, no browser), which says nothing about the interface.
set -uo pipefail
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
HERE="$(cd "$(dirname "$0")" && pwd)"
WEB="$(cd "$1" && pwd)" || exit 2
SRC="$(cd "$2" && pwd)" || exit 2
REPORT="$(dirname "$WEB")/failures.txt"
v="${3:-$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["t3"].removeprefix("v"))' "$HERE/../upstream.json")}"
rm -f "$REPORT"
cannot() { echo "could not try the interface: $1"; exit 2; }

# Without a folder of its own it must not go on: the cleaning below looks for its name.
BOX=$(mktemp -d) && [ -n "$BOX" ] || exit 2
# Everything it starts has this folder in its command, so nothing stays open afterwards.
trap 'pkill -f "$BOX/" 2>/dev/null; sleep 1; pkill -9 -f "$BOX/" 2>/dev/null; rm -rf "$BOX"' EXIT
NPM_CACHE=$(npm config get cache)
mkdir -p "$BOX/home" "$BOX/data/userdata/themes" "$BOX/shots"
# T3_SETTINGS tries other settings, such as the ones that install.sh leaves
SETTINGS="$(cd "${T3_SETTINGS:-$HERE/../settings}" && pwd)" || exit 2
cp "$SETTINGS/keybindings.json" "$SETTINGS/settings.json" "$BOX/data/userdata/"
cp "$SETTINGS"/themes/*.json "$BOX/data/userdata/themes/"

# T3 Code itself, the same version, from npm
npm install --silent --no-audit --no-fund --prefix "$BOX/t3" "t3@$v" >/dev/null 2>&1 || cannot "T3 $v is not on npm"
t3() { env -i PATH="$PATH" HOME="$BOX/home" TMPDIR="$BOX" LANG=en_US.UTF-8 SHELL=/bin/zsh USER="$USER" npm_config_cache="$NPM_CACHE" T3CODE_HOME="$BOX/data" ANTHROPIC_BASE_URL=http://127.0.0.1:9 "$BOX/t3/node_modules/.bin/t3" "$@"; }
port=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')

for p in casa taller; do
  mkdir -p "$BOX/$p"
  printf '# %s\n\nA project to try the interface.\n' "$p" > "$BOX/$p/CLAUDE.md"
  git -C "$BOX/$p" init -q
  git -C "$BOX/$p" add -A
  git -C "$BOX/$p" -c user.name=test -c user.email=test@example.com commit -qm start
done
t3 serve --port "$port" --host 127.0.0.1 --no-browser "$BOX/casa" > "$BOX/server.log" 2>&1 &
# The first start downloads its runtime, which can take a while.
for _ in $(seq 240); do curl -fs -o /dev/null "http://127.0.0.1:$port/" && break; sleep 0.5; done
curl -fs -o /dev/null "http://127.0.0.1:$port/" || cannot "T3 $v did not start"
for p in casa taller; do t3 project add "$BOX/$p" >> "$BOX/server.log" 2>&1; done
for t in "casa/Uno" "casa/Dos" "taller/Tres"; do
  t3 thread start "$BOX/${t%/*}" "hola" --title "Hilo ${t#*/}" --provider claudeAgent --model claude-haiku-5-5 >> "$BOX/server.log" 2>&1 || { tail -5 "$BOX/server.log"; cannot "no sample threads"; }
done
link=$(t3 pair --ttl 10m 2>&1 | grep -oE 'https?://[^ ]*(token|pair)[^ ]*' | head -1)
[ -n "$link" ] || cannot "no way in"

cd "$SRC" || exit 2
node "$HERE/interface.mjs" "$SRC" "$link" "http://127.0.0.1:$port" "$WEB" "$BOX" "$SETTINGS/client-settings.json" > "$BOX/out.txt" 2>&1
code=$?
cat "$BOX/out.txt"
[ -n "${T3_SHOTS:-}" ] && mkdir -p "$T3_SHOTS" && cp "$BOX"/shots/* "$BOX/server.log" "$T3_SHOTS/" 2>/dev/null
[ "$code" = 1 ] && grep '^FAIL' "$BOX/out.txt" > "$REPORT"
exit "$code"
