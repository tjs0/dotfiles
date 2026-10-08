#!/usr/bin/env bash
# herdr-swap-next against a fake herdr: picks the next pane in layout order,
# wraps, and does nothing for a lone pane.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fake="$tmp/herdr"
cat > "$fake" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "pane layout") printf '{"result":{"layout":{"panes":[%s]}}}\n' "$(cat "$PANES")" ;;
  "pane swap") echo "$4 $6" > "$SWAPPED" ;;
esac
FAKE
chmod +x "$fake"
export HERDR_BIN_PATH="$fake" PANES="$tmp/panes" SWAPPED="$tmp/swapped"

run() { rm -f "$SWAPPED"; HERDR_ACTIVE_PANE_ID="$1" "$bin/herdr-swap-next"; cat "$SWAPPED" 2>/dev/null; }

echo '{"pane_id":"w1:p1"},{"pane_id":"w1:p3"},{"pane_id":"w1:p2"}' > "$PANES"
check "$(run w1:p1)" "w1:p1 w1:p3" "swaps with next in layout order"
check "$(run w1:p2)" "w1:p2 w1:p1" "last pane wraps to first"
echo '{"pane_id":"w1:p1"}' > "$PANES"
check "$(run w1:p1)" "" "lone pane: no swap"

exit "$fail"
