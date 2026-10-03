#!/usr/bin/env bash
# Tests for agy-settings-link against a scratch HOME.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
hook="$here/../.bin/agy-settings-link"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
live="$home/.gemini/antigravity-cli/settings.json"
tracked="$home/dotfiles/antigravity/settings.json"
mkdir -p "$(dirname "$live")" "$(dirname "$tracked")"
run() { HOME="$home" "$hook"; }

check "$(run)" "{}" "no tracked copy: prints {}"
check "$([ -e "$live" ] && echo yes || echo no)" no "no tracked copy: leaves live alone"

echo '{"a": 1}' > "$tracked"
run >/dev/null
check "$(readlink "$live")" "$tracked" "missing live: links it"

rm "$live"; echo '{"a": 2}' > "$live"
check "$(run)" "{}" "agy rewrite: prints {}"
check "$(readlink "$live")" "$tracked" "agy rewrite: relinks"
check "$(cat "$tracked")" '{"a": 2}' "agy rewrite: its content lands in the tracked copy"

run >/dev/null
check "$(cat "$tracked")" '{"a": 2}' "already linked: no change"

exit "$fail"
