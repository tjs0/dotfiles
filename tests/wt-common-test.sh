#!/usr/bin/env bash
# Unit tests for wt-common.sh helpers.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
source "$here/../.bin/wt-common.sh"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# wt_validate_name
wt_validate_name "good-name_1.2" 2>/dev/null; check "$?" "0" "valid name accepted"
wt_validate_name "" 2>/dev/null;              check "$?" "1" "empty name rejected"
wt_validate_name "-bad" 2>/dev/null;          check "$?" "1" "leading dash rejected"
wt_validate_name ".bad" 2>/dev/null;          check "$?" "1" "leading dot rejected"
wt_validate_name "bad/name" 2>/dev/null;      check "$?" "1" "slash rejected"
wt_validate_name "bad name" 2>/dev/null;      check "$?" "1" "space rejected"

# wt_main_root + wt_default_branch in a temp repo
tmp="$(mktemp -d)"
git init -q -b main "$tmp"
git -C "$tmp" commit -q --allow-empty -m init
check "$(wt_main_root "$tmp")" "$(git -C "$tmp" rev-parse --show-toplevel)" "main root in main repo"
check "$(wt_default_branch "$tmp")" "main" "default branch falls back to main"

# main root resolves from inside a linked worktree
git -C "$tmp" worktree add -q "$tmp/.worktrees/x" -b x main
check "$(wt_main_root "$tmp/.worktrees/x")" "$(git -C "$tmp" rev-parse --show-toplevel)" "main root from inside worktree"

# not-a-repo returns non-zero
notrepo="$(mktemp -d)"
wt_main_root "$notrepo" >/dev/null 2>&1; check "$?" "1" "non-repo path rejected"

rm -rf "$tmp" "$notrepo"
exit "$fail"
