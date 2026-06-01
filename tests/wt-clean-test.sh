#!/usr/bin/env bash
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"
fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

mkrepo() {
  local d; d="$(mktemp -d)"
  git init -q -b main "$d"
  git -C "$d" commit -q --allow-empty -m init
  echo "$d"
}

# Clean + merged worktree: removed, branch deleted.
tmp="$(mkrepo)"
git -C "$tmp" worktree add -q "$tmp/.worktrees/a" -b a main
"$bin/wt-clean" "$tmp/.worktrees/a" >/dev/null 2>&1; check "$?" "0" "clean worktree removed"
check "$(test -e "$tmp/.worktrees/a" && echo yes || echo no)" "no" "worktree dir gone"
check "$(git -C "$tmp" show-ref --verify --quiet refs/heads/a && echo yes || echo no)" "no" "branch deleted"

# Refuse the main working tree.
"$bin/wt-clean" "$tmp" >/dev/null 2>&1; check "$?" "1" "refuses main working tree"

# Dirty worktree: refused, then forced.
git -C "$tmp" worktree add -q "$tmp/.worktrees/b" -b b main
touch "$tmp/.worktrees/b/dirty.txt"
"$bin/wt-clean" "$tmp/.worktrees/b" >/dev/null 2>&1; check "$?" "1" "dirty worktree refused"
check "$(test -d "$tmp/.worktrees/b" && echo yes)" "yes" "dirty worktree still present"
"$bin/wt-clean" --force "$tmp/.worktrees/b" >/dev/null 2>&1; check "$?" "0" "force removes dirty worktree"
check "$(test -e "$tmp/.worktrees/b" && echo yes || echo no)" "no" "forced worktree gone"

# Unmerged commits: refused, then forced.
git -C "$tmp" worktree add -q "$tmp/.worktrees/c" -b c main
git -C "$tmp/.worktrees/c" commit -q --allow-empty -m "work on c"
"$bin/wt-clean" "$tmp/.worktrees/c" >/dev/null 2>&1; check "$?" "1" "unmerged worktree refused"
"$bin/wt-clean" --force "$tmp/.worktrees/c" >/dev/null 2>&1; check "$?" "0" "force removes unmerged worktree"

# Non-worktree path refused.
notrepo="$(mktemp -d)"
"$bin/wt-clean" "$notrepo" >/dev/null 2>&1; check "$?" "1" "non-worktree path refused"

# BUG 1 regression: worktree under a path WITH A SPACE, clean but unmerged -> must REFUSE without --force.
spaceroot="$(mktemp -d)/with space"
mkdir -p "$spaceroot"
git init -q -b main "$spaceroot"
git -C "$spaceroot" commit -q --allow-empty -m init
git -C "$spaceroot" worktree add -q "$spaceroot/.worktrees/sp" -b sp main
git -C "$spaceroot/.worktrees/sp" commit -q --allow-empty -m "unmerged work"
"$bin/wt-clean" "$spaceroot/.worktrees/sp" >/dev/null 2>&1; check "$?" "1" "space-path unmerged worktree refused"
check "$(test -d "$spaceroot/.worktrees/sp" && echo yes)" "yes" "space-path worktree still present"
check "$(git -C "$spaceroot" show-ref --verify --quiet refs/heads/sp && echo yes)" "yes" "space-path branch still present"
"$bin/wt-clean" --force "$spaceroot/.worktrees/sp" >/dev/null 2>&1; check "$?" "0" "space-path force removes"
check "$(git -C "$spaceroot" show-ref --verify --quiet refs/heads/sp && echo yes || echo no)" "no" "space-path branch deleted on force"

# BUG 2 regression: branch cut from origin/main, fully merged -> removable without --force.
obare="$(mktemp -d)/o.git"; git init -q -b main --bare "$obare"
oclone="$(mktemp -d)/clone"; git clone -q "$obare" "$oclone"
git -C "$oclone" commit -q --allow-empty -m init; git -C "$oclone" push -q origin main; git -C "$oclone" remote set-head origin main
git -C "$oclone" worktree add -q "$oclone/.worktrees/m" -b m origin/main
"$bin/wt-clean" "$oclone/.worktrees/m" >/dev/null 2>&1; check "$?" "0" "origin-based merged worktree removable"
check "$(git -C "$oclone" show-ref --verify --quiet refs/heads/m && echo yes || echo no)" "no" "origin-based branch deleted"

rm -rf "$tmp" "$notrepo" "$(dirname "$spaceroot")" "$(dirname "$obare")" "$(dirname "$oclone")"
exit "$fail"
