#!/usr/bin/env bash
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"
fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# Stub claude so `exec claude` exits cleanly instead of launching the real CLI.
stubdir="$(mktemp -d)"
cat > "$stubdir/claude" <<'EOF'
#!/usr/bin/env bash
echo "CLAUDE_STUB pwd=$PWD"
EOF
chmod +x "$stubdir/claude"
export PATH="$stubdir:$PATH"
export WT_NO_INTERACTIVE=1

tmp="$(mktemp -d)"
git init -q -b main "$tmp"
git -C "$tmp" commit -q --allow-empty -m init

# Happy path: creates worktree, branch, and execs claude in it.
out="$("$bin/wt-new" "$tmp" feature-a 2>&1)"
check "$(test -d "$tmp/.worktrees/feature-a" && echo yes)" "yes" "worktree dir created"
check "$(git -C "$tmp" show-ref --verify --quiet refs/heads/feature-a && echo yes)" "yes" "branch created"
case "$out" in *"CLAUDE_STUB pwd=$tmp/.worktrees/feature-a"*) echo "ok: claude ran inside worktree";; *) echo "FAIL: claude cwd (got: $out)"; fail=1;; esac

# Branches from the CURRENT commit, not origin/<default>.
# Set up an origin whose main is behind the local checkout's HEAD.
obare="$(mktemp -d)/o.git"; git init -q -b main --bare "$obare"
oclone="$(mktemp -d)/clone"; git clone -q "$obare" "$oclone"
git -C "$oclone" commit -q --allow-empty -m base
git -C "$oclone" push -q origin main; git -C "$oclone" remote set-head origin main
git -C "$oclone" commit -q --allow-empty -m "local-only HEAD"   # ahead of origin/main
head="$(git -C "$oclone" rev-parse HEAD)"
"$bin/wt-new" "$oclone" from-head >/dev/null 2>&1
check "$(git -C "$oclone" rev-parse refs/heads/from-head)" "$head" "branch starts at current commit, not origin/main"

# Invalid name: nothing created, non-zero exit.
"$bin/wt-new" "$tmp" "bad name" >/dev/null 2>&1; check "$?" "1" "invalid name exits non-zero"
check "$(test -e "$tmp/.worktrees/bad name" && echo yes || echo no)" "no" "invalid name creates nothing"

# Collision: existing name refused.
"$bin/wt-new" "$tmp" feature-a >/dev/null 2>&1; check "$?" "1" "duplicate name refused"

# Not a repo: non-zero exit.
notrepo="$(mktemp -d)"
"$bin/wt-new" "$notrepo" feature-b >/dev/null 2>&1; check "$?" "1" "non-repo source refused"

rm -rf "$tmp" "$notrepo" "$stubdir" "$(dirname "$obare")" "$(dirname "$oclone")"
exit "$fail"
