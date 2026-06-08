#!/usr/bin/env bash
# Unit tests for claude-tmux-common.sh pure helpers.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
source "$here/../.bin/claude-tmux-common.sh"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# ball_for: state -> ball glyph
check "$(ball_for running)" "🟢" "running -> green"
check "$(ball_for waiting)" "🟡" "waiting -> yellow"
check "$(ball_for idle)"    "⚪" "idle -> grey"
check "$(ball_for '')"      ""   "empty -> nothing"
check "$(ball_for bogus)"   ""   "unknown -> nothing"

# fmt_countdown EPOCH NOW  (NOW fixed at 1000000)
check "$(fmt_countdown 1000000 1000000)" "0m"    "now -> 0m"
check "$(fmt_countdown 999000  1000000)" "0m"    "past -> 0m"
check "$(fmt_countdown 1002700 1000000)" "45m"   "45 min"
check "$(fmt_countdown 1011520 1000000)" "3h12m" "3h12m"
check "$(fmt_countdown 1345600 1000000)" "4d"    "4 days"
check "$(fmt_countdown 1003600 1000000)" "1h0m"  "exactly 1h"
check "$(fmt_countdown 1086400 1000000)" "1d"    "exactly 1 day"

# extract_metrics: tab-separated ctx,5h,5h_reset,7d,7d_reset from stdin JSON
full='{"context_window":{"used_percentage":42},"rate_limits":{"five_hour":{"used_percentage":18,"resets_at":1738425600},"seven_day":{"used_percentage":61,"resets_at":1738857600}}}'
check "$(printf '%s' "$full" | extract_metrics)" "$(printf '42\t18\t1738425600\t61\t1738857600')" "full metrics tsv"

nolim='{"context_window":{"used_percentage":42}}'
check "$(printf '%s' "$nolim" | extract_metrics)" "$(printf '42\t\t\t\t')" "no rate_limits -> ctx only"

one='{"context_window":{"used_percentage":7},"rate_limits":{"five_hour":{"used_percentage":3,"resets_at":111}}}'
check "$(printf '%s' "$one" | extract_metrics)" "$(printf '7\t3\t111\t\t')" "partial rate_limits"

[ "$fail" -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
