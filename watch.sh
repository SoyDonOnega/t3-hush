#!/bin/bash
# Compares what the patches were reviewed against (upstream.json) with what their authors have published.
# Exit 0: nothing new. Exit 10: there is news, in report.md. Any other code: the check failed.
set -euo pipefail
cd "$(dirname "$0")"
pin() { python3 -c 'import json,sys;print(json.load(open("upstream.json"))[sys.argv[1]])' "$1"; }
out="${REPORT:-report.md}"; : > "$out"; news=0
add() { printf '%s\n' "$1" >> "$out"; news=1; }

t3=$(gh api repos/pingdotgg/t3code/releases/latest -q .tag_name)
if [ "$t3" != "$(pin t3)" ]; then
  work=$(mktemp -d)
  git clone -q --depth 1 --branch "$t3" https://github.com/pingdotgg/t3code "$work/src"
  git -C "$work/src" fetch -q --depth 1 origin tag "$(pin t3)"
  fits="yes"
  for p in patches/*.patch; do
    git -C "$work/src" apply --3way --index "$PWD/$p" >/dev/null 2>&1 || { fits="**NO** (fails $(basename "$p"))"; break; }
  done
  add "- **T3 Code**: $(pin t3) → [$t3](https://github.com/pingdotgg/t3code/releases/tag/$t3). Do the patches apply? $fits"
fi

repo_news() { # name, repo
  local old new
  old=$(pin "$1"); new=$(gh api "repos/$2/commits/HEAD" -q .sha)
  [ "$old" = "$new" ] && return 0
  add "- **$1**: [changes not reviewed yet](https://github.com/$2/compare/$old...$new)"
}
repo_news canvas zqkra/preview-canvas

[ "$news" = 0 ] || exit 10
