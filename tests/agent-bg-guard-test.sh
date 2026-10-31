#!/usr/bin/env bash
# Tests for agent-bg-guard.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
guard="$here/../.bin/agent-bg-guard"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# Prints the guard's decision for a command, or "pass" when it prints nothing.
# $2 is run_in_background.
decide() {
  local out
  out="$(jq -nc --arg c "$1" --argjson bg "$2" '{tool_name: "Bash", tool_input: {command: $c, run_in_background: $bg}}' | "$guard")"
  if [ -z "$out" ]; then echo pass; else jq -r '.hookSpecificOutput.permissionDecision' <<<"$out"; fi
}
bg() { decide "$1" true; }

check "$(decide './test.sh' false)" "pass" "foreground command ignored"
check "$(bg './test.sh')" "deny" "unbounded command denied"
check "$(bg 'timeout 30m ./test.sh')" "pass" "command under timeout allowed"
check "$(bg 'timeout -k 10 30m ./test.sh')" "pass" "timeout with options allowed"
check "$(bg 'cd /tmp && timeout 600 make test 2>&1 | tail -50')" "pass" "cd, timeout, pipe to tail allowed"
check "$(bg 'cd /tmp && make test')" "deny" "unbounded command after cd denied"
check "$(bg 'FOO=1 timeout 60 ./run')" "pass" "assignment before timeout allowed"
check "$(bg 'timeout 60 ./a && ./b')" "deny" "second unbounded command denied"
check "$(bg 'until [ -s out ]; do sleep 5; done; cat out')" "deny" "bare until loop denied"
check "$(bg 'while pgrep -f x; do sleep 5; done')" "deny" "bare while loop denied"
check "$(bg $'for f in *; do\n  echo "$f"\ndone')" "deny" "bare for loop denied"
check "$(bg "timeout 20m bash -c 'until [ -s out ]; do sleep 5; done'; cat out")" "pass" "loop under timeout allowed"
check "$(bg 'tail -f log')" "deny" "tail -f denied"
check "$(bg 'sleep 300')" "pass" "sleep allowed"
check "$(bg $'cat > x <<EOF\n./server\nEOF\ntimeout 60 ./run x')" "pass" "heredoc body ignored"

exit "$fail"
