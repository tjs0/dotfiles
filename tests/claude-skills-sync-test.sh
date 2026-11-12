#!/usr/bin/env bash
# Tests for claude-skills-sync against a scratch HOME and local source repos.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
sync="$here/../.bin/claude-skills-sync"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
src="$home/src"
manifest="$home/skills.txt"
skills="$home/.claude/skills"
run() { HOME="$home" XDG_DATA_HOME= CLAUDE_SKILLS_MANIFEST="$manifest" "$sync" >/dev/null 2>&1; }
commit() { git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@t commit -q -m "$2"; }
flags() { grep -c '^disable-model-invocation:' "$1"; }

# Repo "a": skill at the root. Repo "b": skill nested, already declaring false.
mkdir -p "$src/a" "$src/b/skills/b"
printf -- '---\nname: a\ndescription: A.\n---\n\nBody a.\n' > "$src/a/SKILL.md"
printf -- '---\nname: b\ndisable-model-invocation: false\ndescription: B.\n---\nBody b.\n' > "$src/b/skills/b/SKILL.md"
echo ref > "$src/b/skills/b/ref.md"
for r in a b; do git init -q -b main "$src/$r"; commit "$src/$r" init; done
printf '# comment\n\na %s .\nb %s skills/b\n' "$src/a" "$src/b" > "$manifest"

run; check "$?" 0 "first sync succeeds"
check "$(sed -n '4p' "$skills/a/SKILL.md")" "disable-model-invocation: true" "root skill: flag added before closing ---"
check "$(flags "$skills/a/SKILL.md")" 1 "root skill: one flag line"
check "$(tail -1 "$skills/a/SKILL.md")" "Body a." "root skill: body kept"
check "$(test -e "$skills/a/.git" && echo yes || echo no)" no "root skill: .git not copied"
check "$(grep '^disable-model-invocation:' "$skills/b/SKILL.md")" "disable-model-invocation: true" "nested skill: false replaced with true"
check "$(flags "$skills/b/SKILL.md")" 1 "nested skill: one flag line"
check "$(cat "$skills/b/ref.md")" ref "nested skill: sibling files copied"
check "$(test -e "$skills/b/skills" && echo yes || echo no)" no "nested skill: only the skill dir copied"
check "$(git -C "$src/a" diff --stat)" "" "source repo left pristine"

run; check "$(flags "$skills/a/SKILL.md")" 1 "rerun: still one flag line"

# Upstream update: picked up and repatched.
printf -- '---\nname: a\ndescription: A2.\n---\nBody a2.\n' > "$src/a/SKILL.md"
commit "$src/a" update
run; check "$?" 0 "update sync succeeds"
check "$(grep '^description' "$skills/a/SKILL.md")" "description: A2." "update: new content"
check "$(flags "$skills/a/SKILL.md")" 1 "update: repatched"

# Removed from the manifest: deleted. Unmanaged dir of the same name: kept, error.
mkdir -p "$skills/mine"; echo keep > "$skills/mine/SKILL.md"
printf 'a %s .\nmine %s .\n' "$src/a" "$src/a" > "$manifest"
run; check "$?" 1 "unmanaged dir: sync reports failure"
check "$(cat "$skills/mine/SKILL.md")" keep "unmanaged dir: left alone"
check "$(test -e "$skills/b" && echo yes || echo no)" no "dropped skill: removed"

# No frontmatter: error, previous copy kept.
printf 'a %s .\n' "$src/a" > "$manifest"
printf 'no frontmatter\n' > "$src/a/SKILL.md"; commit "$src/a" broken
run; check "$?" 1 "no frontmatter: sync fails"
check "$(grep '^description' "$skills/a/SKILL.md")" "description: A2." "no frontmatter: previous copy kept"

exit "$fail"
