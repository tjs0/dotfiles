#!/usr/bin/env bash
# herdr-agent-manifest against a stub herdr and temp XDG dirs; then, when the
# live server has the overrides loaded, the extra rules on screens.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
bin="$here/../.bin"
fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
log="$tmp/log"
cat > "$tmp/herdr" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$log"
STUB
chmod +x "$tmp/herdr"
export HERDR_BIN_PATH="$tmp/herdr" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config"
remote="$tmp/state/herdr/agent-detection/remote"
out="$tmp/config/herdr/agent-detection"

# No cached remote manifest: fail without writing or reloading.
"$bin/herdr-agent-manifest" claude >/dev/null 2>&1; check "$?" "1" "missing remote exits 1"
check "$([ -e "$out/claude.toml" ] && echo yes || echo no)" "no" "missing remote writes nothing"
check "$([ -e "$log" ] && echo yes || echo no)" "no" "missing remote does not reload"

# An agent with no extra rules is an error, not an empty override.
mkdir -p "$remote"
printf 'id = "codex"\n' > "$remote/codex.toml"
"$bin/herdr-agent-manifest" codex >/dev/null 2>&1; check "$?" "1" "agent without extras exits 1"

# Remotes cached: each override is remote + extra rules, then one reload.
for agent in claude agy; do
  printf 'id = "%s"\nversion = "2099.01.01.1"\n\n[[rules]]\nid = "upstream_rule"\n' "$agent" > "$remote/$agent.toml"
done
"$bin/herdr-agent-manifest" >/dev/null; check "$?" "0" "build exits 0"
check "$(grep -c '^id = "upstream_rule"' "$out/claude.toml")" "1" "claude override keeps remote rules"
check "$(grep -c '^id = "background_agent_panel_working"' "$out/claude.toml")" "1" "claude override adds extra rules"
check "$(grep -c '^id = "background_subagents_working"' "$out/agy.toml")" "1" "agy override adds extra rules"
check "$(grep -c '^# Base: version = "2099.01.01.1"' "$out/agy.toml")" "1" "override names its base version"
check "$(cat "$log")" "server reload-agent-manifests" "server reloads once"
unset HERDR_BIN_PATH XDG_STATE_HOME XDG_CONFIG_HOME

loaded() { herdr agent explain --file /dev/null --agent "$1" 2>/dev/null \
  | grep -q "^manifest: .*/herdr/agent-detection/$1.toml"; }
state() { herdr agent explain --file "$tmp/screen.txt" --agent "$1" 2>/dev/null | sed -n 's/^state: //p'; }
rule="$(printf '─%.0s' $(seq 80))"

# Claude screens. Needs the live server, with the real override loaded.
claude() { # summary-suffix footer [panel rows]
  printf '● Picking up when the gate finishes.\n\n✻ Churned for 26s · done 1:44 PM%s\n\n%s\n❯ \n%s\n  ctx 6%%  5h 7%%  7d 51%%\n%s\n%s' \
    "$1" "$rule" "$rule" "$2" "${3:-}" > "$tmp/screen.txt"
  state claude
}
panel='  ● main
  ◯ general-purpose  Run sleep 120 and reply                         6s · ↓ 32.6k tokens
'
if loaded claude; then
  check "$(claude ' · 1 shell still running' '  -- INSERT -- ⏵⏵ auto mode on · ← for agents · 1 shell')" \
    "working" "one background shell is working"
  check "$(claude '' '  ⏵⏵ auto mode on · 2 shells · ← for agents')" \
    "working" "two background shells, mid-footer, is working"
  check "$(claude '' '  -- INSERT -- ⏵⏵ auto mode on · 1 shell · ← for agents' "$panel")" \
    "working" "background shell above the agent panel is working"
  check "$(claude '' '  -- INSERT -- ⏸ manual mode on · ← for agents' "$panel")" \
    "working" "background agent in the panel is working"
  check "$(claude ' · 1 shell still running' '  ⏵⏵ auto mode on · ← for agents')" \
    "idle" "stale summary note without footer counter is idle"
  check "$(claude '' '  ⏵⏵ auto mode on')" "idle" "no background work is idle"
  printf '%s\n❯ run it in 3 shells · 2 shells please\n  ● main\n  ◯ general-purpose  x\n%s\n  ⏵⏵ auto mode on\n' \
    "$rule" "$rule" > "$tmp/screen.txt"
  check "$(state claude)" "idle" "prompt text mentioning shells or a panel is idle"
  printf '%s\n Bash command\n touch x\n Do you want to proceed?\n ❯ 1. Yes\n   2. No\n Esc to cancel · Tab to amend\n%s' \
    "$rule" "$panel" > "$tmp/screen.txt"
  check "$(state claude)" "blocked" "permission prompt beside the agent panel is blocked"
else
  echo "skip: live Herdr server without the Claude override (run herdr-agent-manifest)"
fi

# agy screens, modeled on Antigravity CLI 1.3.5.
agy() { # footer-suffix [tasks row]
  printf '● Spawned 1 subagent (ctrl+o to expand)\n  Subagent launched.\n%s\n>\n%s\n%s%s\n-- INSERT -- ? for shortcuts          accept-edits · Gemini 3.8 Flash · high%s\n' \
    "$rule" "$rule" "${2:-}" "${2:+$'\n'$rule}" "$1" > "$tmp/screen.txt"
  state agy
}
if loaded agy; then
  check "$(agy ' · 1 subagent(s)' '  ● Agent(self: Command Runner)  Sleep command · 10s')" \
    "working" "agy background subagent is working"
  check "$(agy ' · 1 task(s) · /tasks' '  ● [02:20:27] sleep 60 running')" \
    "idle" "agy background task alone is idle (a dev server never clears it)"
  check "$(agy '')" "idle" "agy with no background work is idle"
  printf '%s\n> run 2 subagent(s) please\n%s\n-- INSERT -- ? for shortcuts   accept-edits · high\n' "$rule" "$rule" > "$tmp/screen.txt"
  check "$(state agy)" "idle" "agy prompt text mentioning subagents is idle"
  printf 'Requesting permission\n  ↑/↓ Navigate · tab Amend · f full diff\n-- esc to cancel    accept-edits · high · 1 subagent(s)\n' > "$tmp/screen.txt"
  check "$(state agy)" "blocked" "agy permission dialog with a subagent running is blocked"
else
  echo "skip: live Herdr server without the agy override (run herdr-agent-manifest)"
fi
rm -rf "$tmp"

[ "$fail" -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
