#!/usr/bin/env bash
# herdr-claude-manifest against a stub herdr and temp XDG dirs; then, when the
# live server has the override loaded, the background-shell rule on screens.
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
out="$tmp/config/herdr/agent-detection/claude.toml"

# No cached remote manifest: fail without writing or reloading.
"$bin/herdr-claude-manifest" >/dev/null 2>&1; check "$?" "1" "missing remote exits 1"
check "$([ -e "$out" ] && echo yes || echo no)" "no" "missing remote writes nothing"
check "$([ -e "$log" ] && echo yes || echo no)" "no" "missing remote does not reload"

# Remote cached: override is remote + extra rules, then the server reloads.
mkdir -p "$tmp/state/herdr/agent-detection/remote"
printf 'id = "claude"\nversion = "2099.01.01.1"\n\n[[rules]]\nid = "upstream_rule"\n' \
  > "$tmp/state/herdr/agent-detection/remote/claude.toml"
"$bin/herdr-claude-manifest" >/dev/null; check "$?" "0" "build exits 0"
check "$(grep -c '^id = "upstream_rule"' "$out")" "1" "override keeps remote rules"
check "$(grep -c '^id = "background_shell_working"' "$out")" "1" "override adds extra rules"
check "$(grep -c '^# Base: version = "2099.01.01.1"' "$out")" "1" "override names its base version"
check "$(cat "$log")" "server reload-agent-manifests" "server reloads"
unset HERDR_BIN_PATH XDG_STATE_HOME XDG_CONFIG_HOME

# Rule on screens. Needs the live server, with the real override loaded.
rule="$(printf '─%.0s' $(seq 80))"
screen() { # summary-suffix footer
  printf '● Picking up when the gate finishes.\n\n✻ Churned for 26s · done 1:44 PM%s\n\n%s\n❯ \n%s\n  ctx 6%%  5h 7%%  7d 51%%\n%s\n' \
    "$1" "$rule" "$rule" "$2" > "$tmp/screen.txt"
  herdr agent explain --file "$tmp/screen.txt" --agent claude 2>/dev/null | sed -n 's/^state: //p'
}
if herdr agent explain --file /dev/null --agent claude 2>/dev/null \
    | grep -q '^manifest: .*/herdr/agent-detection/claude.toml'; then
  check "$(screen ' · 1 shell still running' '  -- INSERT -- ⏵⏵ auto mode on · ← for agents · 1 shell')" \
    "working" "one background shell is working"
  check "$(screen '' '  ⏵⏵ auto mode on · 2 shells · ← for agents')" \
    "working" "two background shells, mid-footer, is working"
  check "$(screen ' · 1 shell still running' '  ⏵⏵ auto mode on · ← for agents')" \
    "idle" "stale summary note without footer counter is idle"
  check "$(screen '' '  ⏵⏵ auto mode on')" "idle" "no background shells is idle"
  printf '%s\n❯ run it in 3 shells · 2 shells please\n%s\n  ⏵⏵ auto mode on\n' "$rule" "$rule" > "$tmp/screen.txt"
  check "$(herdr agent explain --file "$tmp/screen.txt" --agent claude | sed -n 's/^state: //p')" \
    "idle" "prompt text mentioning shells is idle"
else
  echo "skip: live Herdr server without the Claude override (run herdr-claude-manifest)"
fi
rm -rf "$tmp"

[ "$fail" -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
