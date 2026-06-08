# Shared, pure helpers for the claude-tmux-* status scripts. Sourced, not executed.

# Map a Claude pane state to a status ball. Unknown/empty -> empty string.
ball_for() {
  case "$1" in
    running) printf '🟢' ;;
    waiting) printf '🟡' ;;
    idle)    printf '⚪' ;;
  esac
}

# Human duration from NOW until EPOCH: "45m", "3h12m", "4d"; "0m" when expired.
# Days (>=24h) shown as whole days; otherwise h+m or m.
fmt_countdown() {
  local epoch="$1" now="$2" diff
  diff=$(( epoch - now ))
  if [ "$diff" -le 0 ]; then
    printf '0m'
  elif [ "$diff" -ge 86400 ]; then
    printf '%dd' "$(( diff / 86400 ))"
  elif [ "$diff" -ge 3600 ]; then
    printf '%dh%dm' "$(( diff / 3600 ))" "$(( (diff % 3600) / 60 ))"
  else
    printf '%dm' "$(( diff / 60 ))"
  fi
}

# Read statusLine JSON on stdin, print tab-separated:
#   ctx<TAB>5h<TAB>5h_reset<TAB>7d<TAB>7d_reset
# Absent fields become empty strings (positions preserved via // "").
extract_metrics() {
  jq -r '
    [ (.context_window.used_percentage // ""),
      (.rate_limits.five_hour.used_percentage // ""),
      (.rate_limits.five_hour.resets_at // ""),
      (.rate_limits.seven_day.used_percentage // ""),
      (.rate_limits.seven_day.resets_at // "")
    ] | @tsv'
}
