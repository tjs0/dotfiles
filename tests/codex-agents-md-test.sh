#!/usr/bin/env bash
# Tests for codex-agents-md against a temporary CODEX_HOME.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
gen="$here/../.bin/codex-agents-md"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CODEX_HOME="$tmp/codex"
out="$CODEX_HOME/AGENTS.md"
has() { grep -qF -- "$2" "$1" 2>/dev/null && echo yes || echo no; }

"$gen" >/dev/null
check "$?" 0 "generates into an empty CODEX_HOME"
check "$(has "$out" "# Global preferences")" yes "includes the shared instructions"
check "$(has "$out" "## Codex")" yes "includes the Codex section"
shared_line="$(grep -n "# Global preferences" "$out" | cut -d: -f1)"
codex_line="$(grep -n "## Codex" "$out" | cut -d: -f1)"
check "$([ "$shared_line" -lt "$codex_line" ] && echo yes || echo no)" yes "Codex section follows the shared file"

target="$tmp/elsewhere.md"
echo "OLD-TARGET" > "$target"
rm "$out"
ln -s "$target" "$out"
"$gen" >/dev/null
check "$([ -L "$out" ] && echo link || echo file)" file "replaces an old symlink with a file"
check "$(cat "$target")" OLD-TARGET "leaves the old symlink target untouched"
check "$(ls -A "$CODEX_HOME")" AGENTS.md "no temp files left behind"

exit "$fail"
