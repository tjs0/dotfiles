#!/usr/bin/env bash
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"
fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
git init -q -b main "$tmp"
git -C "$tmp" commit -q --allow-empty -m init

check "$("$bin/wt-suggest-name" "$tmp")" "claude-1" "first suggestion is claude-1"

git -C "$tmp" worktree add -q "$tmp/.worktrees/claude-1" -b claude-1 main
check "$("$bin/wt-suggest-name" "$tmp")" "claude-2" "skips existing claude-1"

# Outside a repo: still prints a usable fallback.
notrepo="$(mktemp -d)"
check "$("$bin/wt-suggest-name" "$notrepo")" "claude-1" "fallback outside repo"

# A lingering branch (no worktree dir) is also skipped.
tmp2="$(mktemp -d)"
git init -q -b main "$tmp2"
git -C "$tmp2" commit -q --allow-empty -m init
git -C "$tmp2" branch claude-1
check "$("$bin/wt-suggest-name" "$tmp2")" "claude-2" "skips lingering branch claude-1"
rm -rf "$tmp2"

rm -rf "$tmp" "$notrepo"
exit "$fail"
