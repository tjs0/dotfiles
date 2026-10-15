#!/usr/bin/env bash
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"
fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
git init -q -b main "$tmp"
git -C "$tmp" commit -q --allow-empty -m init

check "$("$bin/wt-suggest-name" "$tmp")" "c1" "first suggestion is c1"

git -C "$tmp" worktree add -q "$tmp/.worktrees/c1" -b c1 main
check "$("$bin/wt-suggest-name" "$tmp")" "c2" "skips existing c1"

# Outside a repo: still prints a usable fallback.
notrepo="$(mktemp -d)"
check "$("$bin/wt-suggest-name" "$notrepo")" "c1" "fallback outside repo"

# A lingering branch (no worktree dir) is also skipped.
tmp2="$(mktemp -d)"
git init -q -b main "$tmp2"
git -C "$tmp2" commit -q --allow-empty -m init
git -C "$tmp2" branch c1
check "$("$bin/wt-suggest-name" "$tmp2")" "c2" "skips lingering branch c1"
rm -rf "$tmp2"

rm -rf "$tmp" "$notrepo"
exit "$fail"
