#!/usr/bin/env bash
# agent-limits and herdr-tab-right against fixture Codex logs, agy cache and
# Claude metrics. No network: the agy cache is fresh, so no refresh runs.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export XDG_CACHE_HOME="$tmp/cache" CODEX_HOME="$tmp/codex" AGY_BIN=/bin/false
now="$(date +%s)"  # resets sit 30s past a minute so the run never ticks over
in2h=$(( now + 7230 )); in3d=$(( now + 3 * 86400 + 60 ))
iso() { date -u -d "@$1" +%Y-%m-%dT%H:%M:%S.123Z; }

check "$("$bin/agent-limits" all)" "" "nothing recorded -> silent"

# Codex: newest rollout wins; within it, the last rate_limits object.
mkdir -p "$CODEX_HOME/sessions/2026/10/01"
rl() { printf '{"type":"event_msg","payload":{"type":"token_count","rate_limits":{"limit_id":"codex","primary":{"used_percent":%s,"window_minutes":300,"resets_at":%s},"secondary":{"used_percent":%s,"window_minutes":10080,"resets_at":%s}}}}\n' "$@"; }
old="$CODEX_HOME/sessions/2026/10/01/rollout-old.jsonl"
new="$CODEX_HOME/sessions/2026/10/01/rollout-new.jsonl"
rl 99 "$in2h" 99 "$in3d" > "$old"; touch -d '1 hour ago' "$old"
{ rl 10 "$in2h" 5 "$in3d"
  printf '{"type":"event_msg","payload":{"type":"token_count","rate_limits":null}}\n'
  rl 66 "$in2h" 12.5 "$in3d"; } > "$new"
check "$("$bin/agent-limits" codex)" "5h 66% (2h0m) │ 7d 12% (3d)" "codex: newest file, last limits"

# agy: groups from the cached /usage reply, remaining -> used.
mkdir -p "$XDG_CACHE_HOME/agent-limits"
cat > "$XDG_CACHE_HOME/agent-limits/agy.json" <<JSON
{"command":{"data":{"groups":[
 {"name":"Gemini Models","buckets":[
  {"window":"weekly","remaining_fraction":0.978,"reset_time":"$(iso "$in3d")"},
  {"window":"5h","remaining_fraction":0.919,"reset_time":"$(iso "$in2h")"}]},
 {"name":"Claude and GPT models","buckets":[
  {"window":"weekly","remaining_fraction":1,"reset_time":"$(iso "$in3d")"},
  {"window":"5h","remaining_fraction":1,"reset_time":"$(iso "$in2h")"}]}]}}}
JSON
check "$("$bin/agent-limits" agy)" "$(printf '%s\n' \
  'gemini 5h 8% (2h0m) │ 7d 2% (3d)' 'claude/gpt 5h 0% (2h0m) │ 7d 0% (3d)')" "agy: both groups"

# Claude: the newest metrics file.
mkdir -p "$XDG_CACHE_HOME/claude-herdr"
printf '%s\n' 40 13 "$in2h" 52 "$in3d" > "$XDG_CACHE_HOME/claude-herdr/w1:p1"
check "$("$bin/agent-limits" all)" "$(printf '%s\n' \
  'claude          5h 13% (2h0m) │ 7d 52% (3d)' \
  'codex           5h 66% (2h0m) │ 7d 12% (3d)' \
  'agy gemini      5h 8% (2h0m) │ 7d 2% (3d)' \
  'agy claude/gpt  5h 0% (2h0m) │ 7d 0% (3d)')" "all: aligned list"

# herdr-tab-right: the focused pane's agent picks the segment.
fake="$tmp/herdr"
printf '#!/bin/sh\ncase "$3" in w2:*) a=codex ;; w3:*) a=agy ;; *) a=shell ;; esac\nprintf %s "{\\"result\\":{\\"pane\\":{\\"agent\\":\\"$a\\"}}}"\n' > "$fake"
chmod +x "$fake"
tab() { HERDR_BIN_PATH="$fake" HERDR_ACTIVE_PANE_ID="$1" "$bin/herdr-tab-right"; }
check "$(tab w1:p1)" "ctx 40% │ 5h 13% (2h0m) │ 7d 52% (3d)" "tab: claude pane"
check "$(tab w2:p1)" "5h 66% (2h0m) │ 7d 12% (3d)" "tab: codex pane"
check "$(tab w3:p1)" "gemini 5h 8% (2h0m) │ 7d 2% (3d) │ claude/gpt 5h 0% (2h0m) │ 7d 0% (3d)" "tab: agy pane, one line"
check "$(tab w4:p1)" "" "tab: other pane silent"

exit "$fail"
