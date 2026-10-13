#!/usr/bin/env bash
# Tests for agents-md against a temporary CODEX_HOME and AGY_CONFIG_HOME.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
gen="$here/../.bin/agents-md"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CODEX_HOME="$tmp/codex" AGY_CONFIG_HOME="$tmp/agy"
has() { grep -qF -- "$2" "$1" 2>/dev/null && echo yes || echo no; }
line() { grep -n -- "$2" "$1" | head -1 | cut -d: -f1; }

"$gen" >/dev/null
check "$?" 0 "generates every agent into empty homes"
for pair in "$CODEX_HOME:## Codex" "$AGY_CONFIG_HOME:## Antigravity"; do
  out="${pair%%:*}/AGENTS.md" section="${pair#*:}"
  check "$(has "$out" "# Global preferences")" yes "$section: includes the shared instructions"
  check "$(has "$out" "$section")" yes "$section: includes its own section"
  check "$([ "$(line "$out" "# Global preferences")" -lt "$(line "$out" "$section")" ] && echo yes || echo no)" yes "$section: own section follows the shared file"
done
check "$(has "$CODEX_HOME/AGENTS.md" "## Antigravity")" no "Codex gets no Antigravity section"
check "$(has "$AGY_CONFIG_HOME/AGENTS.md" "## Codex")" no "agy gets no Codex section"

rm -rf "$CODEX_HOME" "$AGY_CONFIG_HOME"
"$gen" agy >/dev/null
check "$([ -e "$CODEX_HOME/AGENTS.md" ] && echo yes || echo no)" no "an agent argument generates only that agent"

"$gen" bogus >/dev/null 2>&1
check "$?" 2 "rejects an unknown agent"

out="$AGY_CONFIG_HOME/AGENTS.md"
target="$tmp/elsewhere.md"
echo "OLD-TARGET" > "$target"
rm "$out"
ln -s "$target" "$out"
"$gen" agy >/dev/null
check "$([ -L "$out" ] && echo link || echo file)" file "replaces an old symlink with a file"
check "$(cat "$target")" OLD-TARGET "leaves the old symlink target untouched"
check "$(ls -A "$AGY_CONFIG_HOME")" AGENTS.md "no temp files left behind"

exit "$fail"
