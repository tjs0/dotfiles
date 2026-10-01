#!/usr/bin/env bash
# herdr-wt-new / herdr-wt-clean against a stub herdr CLI (never the live server).
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"
fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# Stub herdr: logs argv, answers worktree create / workspace get / worktree remove.
stubdir="$(mktemp -d)"
log="$stubdir/log"
cat > "$stubdir/herdr" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$log"
case "\$1 \$2" in
  "worktree create") echo '{"result":{"root_pane":{"pane_id":"w9:p1"}}}' ;;
  "workspace get")
    if [ "\$3" = "wlinked" ]; then
      echo '{"result":{"workspace":{"worktree":{"is_linked_worktree":true,"checkout_path":"/r/.worktrees/x"}}}}'
    else
      echo '{"result":{"workspace":{}}}'
    fi ;;
  "worktree remove")
    if [ -n "\${STUB_DIRTY:-}" ]; then
      echo '{"error":{"code":"dirty_worktree_requires_force","message":"dirty"}}'; exit 1
    fi
    echo '{"result":{"type":"worktree_removed"}}' ;;
esac
STUB
chmod +x "$stubdir/herdr"
export HERDR_BIN_PATH="$stubdir/herdr" WT_NO_INTERACTIVE=1

tmp="$(mktemp -d)"
git init -q -b main "$tmp"
git -C "$tmp" commit -q --allow-empty -m init
head="$(git -C "$tmp" rev-parse HEAD)"

# new: repo-local path, branch, base at current commit, then claude in the new pane.
: > "$log"
HERDR_ACTIVE_PANE_CWD="$tmp" "$bin/herdr-wt-new" feat >/dev/null 2>&1; check "$?" "0" "new exits 0"
check "$(sed -n 1p "$log")" \
  "worktree create --cwd $tmp --path $tmp/.worktrees/feat --branch feat --base $head --focus" \
  "new creates repo-local worktree off HEAD"
check "$(sed -n 2p "$log")" "pane run w9:p1 claude" "new runs claude in the new pane"

# new from inside a linked worktree still roots at the main tree.
git -C "$tmp" worktree add -q "$tmp/.worktrees/inner" -b inner
: > "$log"
HERDR_ACTIVE_PANE_CWD="$tmp/.worktrees/inner" "$bin/herdr-wt-new" feat2 >/dev/null 2>&1
check "$(sed -n 1p "$log" | cut -d' ' -f3-6)" "--cwd $tmp --path $tmp/.worktrees/feat2" "new from a worktree uses the main root"

# new refuses: bad name, existing branch, not a repo. Herdr never called.
: > "$log"
HERDR_ACTIVE_PANE_CWD="$tmp" "$bin/herdr-wt-new" "bad name" >/dev/null 2>&1; check "$?" "1" "invalid name exits 1"
HERDR_ACTIVE_PANE_CWD="$tmp" "$bin/herdr-wt-new" inner >/dev/null 2>&1; check "$?" "1" "existing branch exits 1"
notrepo="$(mktemp -d)"
HERDR_ACTIVE_PANE_CWD="$notrepo" "$bin/herdr-wt-new" x >/dev/null 2>&1; check "$?" "1" "not a repo exits 1"
check "$(wc -l < "$log")" "0" "refusals never call herdr"

# clean: removes a linked worktree workspace.
: > "$log"
"$bin/herdr-wt-clean" wlinked >/dev/null 2>&1; check "$?" "0" "clean exits 0"
check "$(sed -n 2p "$log")" "worktree remove --workspace wlinked" "clean removes without --force"

# clean: refuses a non-worktree workspace without calling remove.
: > "$log"
"$bin/herdr-wt-clean" wplain >/dev/null 2>&1; check "$?" "1" "non-worktree exits 1"
check "$(grep -c 'worktree remove' "$log")" "0" "non-worktree never removed"

# clean: dirty -> exit 1 with the force hint.
out="$(STUB_DIRTY=1 "$bin/herdr-wt-clean" wlinked 2>&1)"; check "$?" "1" "dirty exits 1"
case "$out" in *"--workspace wlinked --force"*) echo "ok: dirty prints force hint";; *) echo "FAIL: dirty force hint (got: $out)"; fail=1;; esac

rm -rf "$stubdir" "$tmp" "$notrepo"
[ "$fail" -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
