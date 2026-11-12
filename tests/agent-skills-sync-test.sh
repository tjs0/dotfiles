#!/usr/bin/env bash
# Tests for agent-skills-sync against a scratch HOME and local source repos.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
sync="$here/../.bin/agent-skills-sync"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
src="$home/src"
manifest="$home/skills.txt"
base="$home/.local/share/agent-skills"
roots=("$home/.claude/skills" "$home/.agents/skills" "$home/.gemini/config/skills")
run() { HOME="$home" XDG_DATA_HOME= AGENT_SKILLS_MANIFEST="$manifest" "$sync" >/dev/null 2>&1; }
commit() { git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@t commit -q -m "$2"; }
flags() { grep -c '^disable-model-invocation:' "$1"; }
exists() { if [ -e "$1" ] || [ -L "$1" ]; then echo yes; else echo no; fi; }

# Repo "a": skill at the root, no Codex metadata.
# Repo "b": skill nested, declaring false, with an openai.yaml that has a policy.
mkdir -p "$src/a" "$src/b/skills/b/agents"
printf -- '---\nname: a\ndescription: A.\n---\n\nBody a.\n' > "$src/a/SKILL.md"
printf -- '---\nname: b\ndisable-model-invocation: false\ndescription: B.\n---\nBody b.\n' > "$src/b/skills/b/SKILL.md"
printf 'interface:\n  display_name: "B"\npolicy:\n  allow_implicit_invocation: true\n  other: 1\nlast: 2\n' > "$src/b/skills/b/agents/openai.yaml"
for r in a b; do git init -q -b main "$src/$r"; commit "$src/$r" init; done
printf '# comment\n\na %s .\nb %s skills/b\n' "$src/a" "$src/b" > "$manifest"

run; check "$?" 0 "first sync succeeds"
for root in "${roots[@]}"; do
  check "$(readlink "$root/a")" "$base/skills/a" "linked into ${root#"$home"/}"
done
a="$base/skills/a"; b="$base/skills/b"
check "$(sed -n '4p' "$a/SKILL.md")" "disable-model-invocation: true" "root skill: flag added before closing ---"
check "$(flags "$a/SKILL.md")" 1 "root skill: one flag line"
check "$(tail -1 "$a/SKILL.md")" "Body a." "root skill: body kept"
check "$(exists "$a/.git")" no "root skill: .git not copied"
check "$(cat "$a/agents/openai.yaml")" "$(printf 'policy:\n  allow_implicit_invocation: false')" "root skill: openai.yaml created with policy"
check "$(grep '^disable-model-invocation:' "$b/SKILL.md")" "disable-model-invocation: true" "nested skill: false replaced with true"
check "$(cat "$b/agents/openai.yaml")" "$(printf 'interface:\n  display_name: "B"\npolicy:\n  allow_implicit_invocation: false\n  other: 1\nlast: 2')" "nested skill: existing policy set to false, rest kept"
check "$(exists "$b/skills")" no "nested skill: only the skill dir copied"
check "$(git -C "$src/a" status --short)" "" "source repo left pristine"

run
check "$(flags "$a/SKILL.md")" 1 "rerun: still one flag line"
check "$(grep -c allow_implicit_invocation "$b/agents/openai.yaml")" 1 "rerun: still one policy line"

# Upstream update: picked up and repatched.
printf -- '---\nname: a\ndescription: A2.\n---\nBody a2.\n' > "$src/a/SKILL.md"
commit "$src/a" update
run; check "$?" 0 "update sync succeeds"
check "$(grep '^description' "$a/SKILL.md")" "description: A2." "update: new content"
check "$(flags "$a/SKILL.md")" 1 "update: repatched"

# Removed from the manifest: links, copy and clone deleted.
# An unmanaged dir with a skill's name: kept, error, other agents still linked.
mkdir -p "$home/.agents/skills/mine"; echo keep > "$home/.agents/skills/mine/SKILL.md"
printf 'a %s .\nmine %s .\n' "$src/a" "$src/a" > "$manifest"
run; check "$?" 1 "unmanaged dir: sync reports failure"
check "$(cat "$home/.agents/skills/mine/SKILL.md")" keep "unmanaged dir: left alone"
check "$(readlink "$home/.claude/skills/mine")" "$base/skills/mine" "unmanaged dir: other agents still linked"
for root in "${roots[@]}"; do
  check "$(exists "$root/b")" no "dropped skill: unlinked from ${root#"$home"/}"
done
check "$(exists "$b")$(exists "$base/repos/b")" nono "dropped skill: copy and clone removed"

# No frontmatter: error, previous copy kept.
printf 'a %s .\n' "$src/a" > "$manifest"
printf 'no frontmatter\n' > "$src/a/SKILL.md"; commit "$src/a" broken
run; check "$?" 1 "no frontmatter: sync fails"
check "$(grep '^description' "$a/SKILL.md")" "description: A2." "no frontmatter: previous copy kept"

exit "$fail"
