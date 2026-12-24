#!/bin/bash
# Publishes the interface already built, with its settings, for install.sh. One release per version of
# this interface, with three files for each T3 Code it is built for; with nothing new it does nothing.
#   release.sh <web folder>, with the file version of build.sh beside it
set -uo pipefail
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="SoyDonOnega/t3-hush"
say() { echo "$(date '+%F %T') $1"; }
WEB="$(cd "$1" && pwd)" || exit 1
cd "$DIR" || exit 1
read -r v built < "$WEB/../version" || { say "nothing built to publish"; exit 1; }
[ "$built" = "$(git rev-parse HEAD:patches)" ] || { say "the built interface is not the one in the repo, not published"; exit 1; }
[ -z "$(git status --porcelain -- patches settings install.sh LICENSE licenses upstream.json)" ] || { say "changes without saving, not published"; exit 1; }
mine=$(python3 -c 'import json; print(json.load(open("upstream.json"))["version"])') || exit 1
key="$built $(git rev-parse HEAD:settings) $(git rev-parse HEAD:install.sh)"
name="for-t3-code-$v"

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
gh release download "v$mine" -R "$REPO" -p "$name.interface" -O "$TMP/now" 2>/dev/null
[ "$key" = "$(cat "$TMP/now" 2>/dev/null)" ] && { say "installer up to date ($mine, T3 $v)"; exit 0; }
mkdir "$TMP/all"
cp -cR "$WEB" "$TMP/all/web" && cp -R settings install.sh LICENSE licenses "$TMP/all/" || exit 1
COPYFILE_DISABLE=1 tar --no-xattrs -czf "$TMP/$name.tar.gz" -C "$TMP/all" . || exit 1
# install.sh saves it as tar.gz
echo "$(shasum -a 256 "$TMP/$name.tar.gz" | cut -d' ' -f1)  tar.gz" > "$TMP/$name.tar.gz.sha256"
# Small, so install.sh can tell whether there is anything new before downloading the rest. It goes
# last: while it is the old one, nobody downloads a release half replaced.
echo "$key" > "$TMP/$name.interface"
gh release view "v$mine" -R "$REPO" >/dev/null 2>&1 ||
  gh release create "v$mine" -R "$REPO" --title "T3 Hush $mine" --notes "Install it with install.sh, as the README says. It picks the files for your T3 Code." >/dev/null || { say "installer not published"; exit 1; }
gh release upload "v$mine" -R "$REPO" --clobber "$TMP/$name.tar.gz" "$TMP/$name.tar.gz.sha256" >/dev/null &&
  gh release upload "v$mine" -R "$REPO" --clobber "$TMP/$name.interface" >/dev/null && say "installer published ($mine, T3 $v)" || { say "installer not published"; exit 1; }
