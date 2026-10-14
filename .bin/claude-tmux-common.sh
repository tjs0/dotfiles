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

# One rate-limit window: "5h 18% 3h12m", or "5h 0%" once RESET has passed.
fmt_window() {
  local name="$1" pct="$2" reset="$3" now="$4"
  if [ -n "$reset" ] && [ "$reset" -le "$now" ]; then
    printf '%s 0%%' "$name"
  else
    printf '%s %s%% %s' "$name" "${pct%.*}" "$(fmt_countdown "${reset:-0}" "$now")"
  fi
}

# Render the status segment from raw metrics (any may be empty):
#   fmt_right CTX FIVE RESET5 SEVEN RESET7 NOW
#   -> "ctx 42%  5h 18% 3h12m  7d 61% 4d"
# Each segment shows only when its percentage is present; all empty -> nothing.
# A window whose reset has passed shows "0%": the recorded usage is stale.
fmt_right() {
  local ctx="$1" five="$2" reset5="$3" seven="$4" reset7="$5" now="$6"
  local seg=() out s
  [ -n "$ctx" ] && seg+=("ctx ${ctx%.*}%")
  [ -n "$five" ] && seg+=("$(fmt_window 5h "$five" "$reset5" "$now")")
  [ -n "$seven" ] && seg+=("$(fmt_window 7d "$seven" "$reset7" "$now")")
  [ "${#seg[@]}" -eq 0 ] && return 0
  out="${seg[0]}"
  for s in "${seg[@]:1}"; do out="$out  $s"; done
  printf '%s' "$out"
}

# Per-pane metrics file for Herdr, which has no tmux-style pane options:
# five lines (ctx / 5h / 5h_reset / 7d / 7d_reset), as extract_metrics prints.
herdr_metrics_file() {
  printf '%s/claude-herdr/%s' "${XDG_CACHE_HOME:-$HOME/.cache}" "$1"
}

# Account-wide Claude limits, four lines (5h / 5h_reset / 7d / 7d_reset). Every
# session's statusLine merges into it and nothing deletes it, so sessions agree
# and the numbers outlive the last session.
claude_limits_file() {
  printf '%s/agent-limits/claude' "${XDG_CACHE_HOME:-$HOME/.cache}"
}

# One window of the merge: OLDPCT OLDRESET NEWPCT NEWRESET -> "PCT RESET".
# A session reports the limits it last saw, so an idle one reports stale usage.
# A reset over an hour later is a newer window, which wins outright; within an
# hour it is the same window, where usage only grows, so the higher one wins.
merge_window() {
  awk -v op="$1" -v or="$2" -v np="$3" -v nr="$4" 'BEGIN {
    if (np == "") { p = op; r = or }
    else if (op == "" || nr - or > 3600) { p = np; r = nr }
    else if (or - nr > 3600) { p = op; r = or }
    else { p = (np + 0 > op + 0) ? np : op; r = (nr + 0 > or + 0) ? nr : or }
    print p " " r
  }'
}

# Merge FIVE RESET5 SEVEN RESET7 into the account file under a lock and print
# the merged four lines.
merge_claude_limits() {
  local f m w5 w7
  f="$(claude_limits_file)"
  mkdir -p "$(dirname "$f")" 2>/dev/null || return 0
  {
    flock -w 2 9 || return 0
    m=(); [ -r "$f" ] && mapfile -t m < "$f"
    w5="$(merge_window "${m[0]:-}" "${m[1]:-}" "$1" "$2")"
    w7="$(merge_window "${m[2]:-}" "${m[3]:-}" "$3" "$4")"
    printf '%s\n' "${w5% *}" "${w5#* }" "${w7% *}" "${w7#* }" > "$f.tmp" \
      && mv -f "$f.tmp" "$f"
    cat "$f"
  } 9> "$f.lock"
}

# Background-task output dir for a Claude session, derived from a hook's
# transcript_path. The /tmp task registry reuses the SAME encoded project name
# as ~/.claude/projects, so we lift it straight off the transcript path instead
# of re-encoding cwd ourselves:
#   transcript: .../projects/<ENCODED>/<SESSION>.jsonl
#   tasks dir:  /tmp/claude-<uid>/<ENCODED>/<SESSION>/tasks
# Prints nothing (and fails) when given an empty path.
tasks_dir_for() {
  local tp="$1"
  [ -n "$tp" ] || return 1
  local enc sess
  enc="$(basename "$(dirname "$tp")")"
  sess="$(basename "${tp%.jsonl}")"
  printf '/tmp/claude-%s/%s/%s/tasks' "$(id -u)" "$enc" "$sess"
}

# True (0) iff the subagent transcript FILE belongs to an agent still working:
# its last assistant entry has not ended the turn (stop_reason "end_turn").
# An agent killed mid-turn never writes end_turn, so a transcript untouched for
# AGENT_STALE_MIN minutes counts as dead rather than pinning the ball green.
AGENT_STALE_MIN="${AGENT_STALE_MIN:-60}"
agent_running() {
  local f="$1"
  [ -f "$f" ] || return 1
  [ -n "$(find "$f" -mmin "-$AGENT_STALE_MIN" 2>/dev/null)" ] || return 1
  local stop
  stop="$(tail -n 50 "$f" | jq -rs \
    '[.[] | select(.type == "assistant")] | last | .message.stop_reason // ""' \
    2>/dev/null)"
  [ "$stop" != "end_turn" ]
}

# True (0) iff any background task in DIR is still running. Two kinds:
#   shell/monitor: a regular <id>.output file; the live process keeps stdout
#                  open on it and releases the fd on exit (checked with fuser).
#   agent:         <id>.output is a symlink to the subagent's transcript, which
#                  no process holds open, so ask agent_running instead.
bg_tasks_running() {
  local dir="$1"
  [ -d "$dir" ] || return 1
  local f shells=()
  for f in "$dir"/*.output; do
    [ -e "$f" ] || [ -L "$f" ] || continue   # glob matched nothing
    if [ -L "$f" ]; then
      agent_running "$(readlink -f "$f")" && return 0
    else
      shells+=( "$f" )
    fi
  done
  [ "${#shells[@]}" -gt 0 ] || return 1
  fuser "${shells[@]}" >/dev/null 2>&1
}

# Read statusLine JSON on stdin, print one metric per line, in order:
#   ctx / 5h / 5h_reset / 7d / 7d_reset
# Absent fields become empty lines (positions preserved via // "").
#
# NB: one-per-line + mapfile, NOT @tsv + `read`. Tab is IFS whitespace, so
# `IFS=$'\t' read` collapses consecutive tabs and drops empty fields, which
# left-shifts a missing percentage's neighbours -- that's how reset-at epochs
# end up rendered as "5h 1781037000%". Newlines + mapfile keep positions exact.
extract_metrics() {
  jq -r '
    (.context_window.used_percentage // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.five_hour.resets_at // ""),
    (.rate_limits.seven_day.used_percentage // ""),
    (.rate_limits.seven_day.resets_at // "")'
}
