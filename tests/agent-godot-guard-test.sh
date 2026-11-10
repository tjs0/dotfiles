#!/usr/bin/env bash
# Tests for agent-godot-guard in both hook protocols.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
guard="$here/../.bin/agent-godot-guard"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# Prints the deny decision the guard returns for a command, or "pass" when it
# prints nothing.
decide() {
  local out
  out="$(jq -nc --arg c "$2" "$1" | "$guard")"
  if [ -z "$out" ]; then echo pass; else jq -r "$3" <<<"$out"; fi
}
claude() { decide '{tool_name: "Bash", tool_input: {command: $c}}' "$1" '.hookSpecificOutput.permissionDecision'; }
agy() { decide '{toolCall: {name: "run_command", args: {CommandLine: $c}}}' "$1" '.decision'; }

for proto in claude agy; do
  check "$($proto 'godot --path .')" "deny" "$proto: windowed launch denied"
  check "$($proto 'timeout 60 godot --path .')" "deny" "$proto: windowed launch under timeout denied"
  check "$($proto 'xvfb-run -a godot --path .')" "deny" "$proto: xvfb launch with audio denied"
  check "$($proto 'godot --headless --path .')" "pass" "$proto: headless launch allowed"
  check "$($proto 'xvfb-run -a godot --audio-driver Dummy')" "deny" "$proto: xvfb launch without the x11 driver denied"
  check "$($proto 'xvfb-run -a godot --display-driver x11 --audio-driver Dummy')" "pass" "$proto: silent x11 xvfb launch allowed"
  check "$($proto 'env -u WAYLAND_DISPLAY xvfb-run -a -s "-screen 0 640x360x24" godot --display-driver=x11 --audio-driver=Dummy')" "pass" "$proto: env-wrapped x11 xvfb launch allowed"
  check "$($proto '"$GODOT" --path game')" "deny" "$proto: windowed \$GODOT launch denied"
  check "$($proto '"${GODOT:-godot}" --headless --path game')" "pass" "$proto: headless \${GODOT:-godot} launch allowed"
  check "$($proto 'godot --version')" "pass" "$proto: --version allowed"
  check "$($proto 'ls -la')" "pass" "$proto: non-Godot command allowed"
  check "$($proto $'cat > x.json <<\'EOF\'\n"godot-guard": 1\ngodot --path .\nEOF')" "pass" "$proto: heredoc body ignored"
  check "$($proto $'cat > x <<EOF\nhi\nEOF\ngodot --path .')" "deny" "$proto: launch after heredoc denied"
  check "$($proto $'git commit -m "docs: notes\nrun without --fixed-fps; godot-patterns and\nmore"')" "pass" "$proto: godot word inside a multi-line quoted string ignored"
  check "$($proto $'echo "a\nb"; godot --path .')" "deny" "$proto: launch after a multi-line quoted string denied"
  check "$($proto 'godot-patterns --path .')" "pass" "$proto: a command that only starts with godot is not Godot"
  check "$($proto 'godot4 --path .')" "deny" "$proto: windowed godot4 launch denied"
  check "$($proto '/opt/Godot_v4.3-stable_linux.x86_64 --path .')" "deny" "$proto: windowed versioned binary denied"
  check "$($proto '"${GODOT:-/usr/bin/godot}" --path .')" "deny" "$proto: windowed \${GODOT:-path} launch denied"
  check "$($proto '"$GODOT_BIN" --path .')" "deny" "$proto: windowed \$GODOT_BIN launch denied"
done

exit "$fail"
