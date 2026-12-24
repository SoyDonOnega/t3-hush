#!/bin/bash
# Publishes the interface already built, with its settings, for install.sh. One release per T3 Code
# version, replaced when the interface or the settings change; with nothing new it does nothing.
#   release.sh <web folder>, with the file version of build.sh beside it
set -uo pipefail
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="SoyDonOnega/t3-adhd-approach"
say() { echo "$(date '+%F %T') $1"; }
WEB="$(cd "$1" && pwd)" || exit 1
cd "$DIR" || exit 1
read -r v built < "$WEB/../version" || { say "nothing built to publish"; exit 1; }
[ "$built" = "$(git rev-parse HEAD:patches)" ] || { say "the built interface is not the one in the repo, not published"; exit 1; }
[ -z "$(git status --porcelain -- patches settings install.sh LICENSE licenses)" ] || { say "changes without saving, not published"; exit 1; }
key="$built $(git rev-parse HEAD:settings) $(git rev-parse HEAD:install.sh)"
now=$(gh release view "v$v" -R "$REPO" --json body,assets -q '.body + " " + (.assets | length | tostring)' 2>/dev/null)
case "$now" in *"$key"*" 3") say "installer up to date ($v)"; exit 0 ;; esac

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/all"
cp -cR "$WEB" "$TMP/all/web" && cp -R settings install.sh LICENSE licenses "$TMP/all/" || exit 1
COPYFILE_DISABLE=1 tar --no-xattrs -czf "$TMP/adhd-approach.tar.gz" -C "$TMP/all" . || exit 1
(cd "$TMP" && shasum -a 256 adhd-approach.tar.gz > adhd-approach.tar.gz.sha256)
# Small, so install.sh can tell whether there is anything new before downloading the rest
echo "$built" > "$TMP/interface"
[ -n "$now" ] || gh release create "v$v" -R "$REPO" --title "For T3 Code $v" --notes "" >/dev/null || { say "installer not published"; exit 1; }
gh release upload "v$v" -R "$REPO" --clobber "$TMP/adhd-approach.tar.gz" "$TMP/adhd-approach.tar.gz.sha256" "$TMP/interface" >/dev/null &&
  gh release edit "v$v" -R "$REPO" --notes "The interface built for T3 Code $v. Install it with install.sh.

$key" >/dev/null && say "installer published ($v)" || { say "installer not published"; exit 1; }
