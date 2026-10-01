#!/usr/bin/env bash
# Tests for agy-superpowers-rules against a fake plugin and config dir.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
gen="$here/../.bin/agy-superpowers-rules"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
skill="$tmp/superpowers/skills/using-superpowers"
mkdir -p "$skill/references"
echo "SKILL-BODY" > "$skill/SKILL.md"
echo "AGY-TOOLS" > "$skill/references/antigravity-tools.md"
export AGY_SUPERPOWERS_ROOT="$tmp/superpowers" AGY_CONFIG_DIR="$tmp/config"
out="$tmp/config/plugins/superpowers-bootstrap"
has() { grep -q "$2" "$1" 2>/dev/null && echo yes || echo no; }

"$gen" >/dev/null
check "$?" 0 "generates with the skill installed"
check "$(has "$out/rules/AGENTS.md" SKILL-BODY)" yes "rule inlines the skill"
check "$(has "$out/rules/AGENTS.md" AGY-TOOLS)" yes "rule inlines the tool mapping"
check "$(jq -r .name "$out/plugin.json")" superpowers-bootstrap "manifest names the plugin"

echo "SKILL-V2" > "$skill/SKILL.md"
"$gen" >/dev/null
check "$(has "$out/rules/AGENTS.md" SKILL-V2)" yes "rerun picks up the new skill"

rm "$skill/SKILL.md"
"$gen" >/dev/null 2>&1
check "$([ $? -ne 0 ] && echo failed || echo succeeded)" failed "missing skill fails"
check "$(has "$out/rules/AGENTS.md" SKILL-V2)" yes "missing skill keeps the existing rule"
check "$(ls -A "$out/rules")" AGENTS.md "no temp files left behind"

exit "$fail"
