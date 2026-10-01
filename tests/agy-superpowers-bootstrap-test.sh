#!/usr/bin/env bash
# Tests for agy-superpowers-bootstrap against a fake plugin and state dir.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
hook="$here/../.bin/agy-superpowers-bootstrap"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
skill="$tmp/plugin/skills/using-superpowers"
mkdir -p "$skill/references"
echo "SKILL-BODY" > "$skill/SKILL.md"
echo "AGY-TOOLS" > "$skill/references/antigravity-tools.md"
export AGY_SUPERPOWERS_ROOT="$tmp/plugin" XDG_STATE_HOME="$tmp/state"

# Prints the injected message for a payload, or "none" when nothing is injected.
run() { "$hook" <<<"$1" | jq -r '.injectSteps[0].userMessage // "none"'; }
has() { grep -q "$2" <<<"$1" && echo yes || echo no; }

first="$(run '{"conversationId":"c1"}')"
check "$(has "$first" SKILL-BODY)" yes "first invocation injects the skill"
check "$(has "$first" AGY-TOOLS)" yes "first invocation injects the tool mapping"
check "$(run '{"conversationId":"c1"}')" none "second invocation injects nothing"
check "$(has "$(run '{"conversationId":"c2"}')" SKILL-BODY)" yes "new conversation injects again"
check "$(run '{}')" none "missing conversationId injects nothing"
check "$(run 'not json')" none "bad payload injects nothing"

touch -d '40 days ago' "$tmp/state/agy-superpowers-bootstrap/c1"
run '{"conversationId":"c3"}' >/dev/null
check "$([ -e "$tmp/state/agy-superpowers-bootstrap/c1" ] && echo kept || echo pruned)" pruned "old state pruned"

rm "$skill/SKILL.md"
check "$(run '{"conversationId":"c4"}')" none "missing skill injects nothing"
check "$(run '{"conversationId":"c4"}')" none "missing skill leaves no state"
echo "SKILL-BODY" > "$skill/SKILL.md"
check "$(has "$(run '{"conversationId":"c4"}')" SKILL-BODY)" yes "skill restored injects on retry"

exit "$fail"
