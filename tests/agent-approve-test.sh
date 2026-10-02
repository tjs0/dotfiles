#!/usr/bin/env bash
# Tests for agent-approve against a scratch git repo.
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
hook="$here/../.bin/agent-approve"

fail=0
check() { if [ "$1" = "$2" ]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; fail=1; fi; }

# Not under /tmp: the hook treats /tmp as a safe write target.
tmp="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/agent-approve-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
repo="$tmp/repo"
outside="$tmp/outside"
other="$tmp/other"
mkdir -p "$repo/scripts" "$repo/sub" "$outside" "$other"
git -C "$repo" init -q
git -C "$other" init -q
printf '#!/bin/sh\necho hi\n' > "$repo/scripts/test.sh"
chmod +x "$repo/scripts/test.sh"
echo 'print(1)' > "$repo/tool.py"
echo 'print(1)' > "$outside/tool.py"
ln -s "$outside" "$repo/escape"

# Prints "allow" when the hook approves a command run from $2 (default: the
# repo root), or "pass" when it stays out of it.
decide() {
  local cwd="${2:-$repo}" out
  out="$(jq -nc --arg c "$1" --arg cwd "$cwd" --arg ws "$repo" '{
    toolCall: {name: "run_command", args: {CommandLine: $c, Cwd: $cwd}},
    workspacePaths: [$ws], artifactDirectoryPath: "/nonexistent/artifacts"}' | "$hook")"
  if [ -z "$out" ]; then echo pass; else jq -r .decision <<<"$out"; fi
}

# Read-only commands
check "$(decide 'grep -rn foo . | head -5')" allow "read-only pipeline"
check "$(decide 'cat /etc/hostname')" allow "reads outside the repo"
check "$(decide "awk '{print \$1}' x")" allow "awk field reference in single quotes"
check "$(decide 'find . -name "*.gd"')" allow "plain find"
check "$(decide 'find . -name x -delete')" pass "find -delete"
check "$(decide 'find . -exec rm {} \;')" pass "find -exec"
check "$(decide "awk '{system(\"rm x\")}' f")" pass "awk system()"
check "$(decide 'rg --pre ./x foo')" pass "rg --pre runs a command"
check "$(decide "sed 's/a/b/e' f")" pass "sed e flag executes"
check "$(decide "sed -n '/x/p' f")" allow "read-only sed"
check "$(decide 'ls | xargs wc -l')" allow "xargs running a read-only command"
check "$(decide 'ls | xargs rm')" pass "xargs running a write"
check "$(decide 'sort -o /etc/x f')" pass "sort -o outside the repo"
check "$(decide 'sort -o out.txt f')" allow "sort -o inside the repo"
check "$(decide 'LD_PRELOAD=/x.so ls')" pass "dangerous env assignment"
check "$(decide 'NO_COLOR=1 ls')" allow "benign env assignment"
check "$(decide 'sudo ls')" pass "sudo"
check "$(decide 'curl https://example.com')" pass "network command"

# Opaque constructs
check "$(decide 'ls $(cat x)')" pass "command substitution"
check "$(decide 'echo "$(rm -rf x)"')" pass "command substitution in double quotes"
check "$(decide 'ls `pwd`')" pass "backticks"
check "$(decide 'cat <(rm -rf x)')" pass "process substitution"
check "$(decide $'cat "a\nls " ;bash -c x')" pass "multi-line quoted string"
check "$(decide $'cat > notes.txt <<\'EOF\'\n$HOME\nEOF')" allow "quoted heredoc body is data"
check "$(decide $'cat > notes.txt <<EOF\n$(rm -rf /)\nEOF')" pass "unquoted heredoc body expands"

# Writes
check "$(decide 'rm -rf build sub/x.tmp')" allow "rm inside the repo"
check "$(decide 'mkdir -p a/b && touch a/b/c && mv a/b/c a/d')" allow "chained writes inside"
check "$(decide 'rm ../outside/tool.py')" pass "rm outside via .."
check "$(decide 'rm .git/HEAD')" pass "rm inside .git"
check "$(decide 'rm -rf .')" pass "rm the repo root"
check "$(decide 'rm -rf sub/.*')" pass "dot glob can reach .."
check "$(decide 'rm {/etc/passwd,x}')" pass "brace expansion"
check "$(decide 'rm escape/tool.py')" pass "symlink out of the repo"
check "$(decide 'rm ~/x')" pass "tilde path"
check "$(decide 'echo hi > out.txt 2>&1')" allow "redirect inside the repo"
check "$(decide 'echo hi > /etc/x')" pass "redirect outside the repo"
check "$(decide 'echo hi >> /dev/null')" allow "redirect to /dev/null"
check "$(decide 'cp x /tmp/y')" allow "write to /tmp"
check "$(decide 'hostname 2>/dev/null')" allow "fd number before a redirect is not an argument"
check "$(decide 'cd / && echo x >&2')" allow "fd duplication is not a file"
check "$(decide "sed -i 's/a/b/' f")" allow "sed -i inside the repo"
check "$(decide "sed -i 's/a/b/' /etc/f")" pass "sed -i outside the repo"
check "$(decide 'echo x | tee log.txt')" allow "tee inside the repo"
check "$(decide 'cd sub && rm x')" allow "cd inside then write"
check "$(decide "cd $outside && rm tool.py")" pass "cd outside then write"
check "$(decide 'rm ../x' "$repo/sub")" allow "relative write from a subdirectory"

# Repo tools
check "$(decide 'timeout 60s ./scripts/test.sh tests/foo_test.gd')" allow "repo script under timeout"
check "$(decide 'scripts/test.sh' "$repo")" allow "repo script without ./"
check "$(decide "$outside/tool.py")" pass "executable outside the repo"
check "$(decide 'python3 tool.py --flag')" allow "interpreter on a repo script"
check "$(decide "python3 $outside/tool.py")" pass "interpreter on an outside script"
check "$(decide 'python3 -c "print(1)"')" pass "inline python"
check "$(decide 'bash -c "ls"')" pass "inline bash"
check "$(decide 'python3 -m pytest -q')" allow "python -m pytest"
check "$(decide 'godot --headless --path . -s x.gd')" allow "headless godot"
check "$(decide 'godot --path .')" pass "windowed godot"
check "$(decide 'xvfb-run -a godot --audio-driver Dummy --path .')" allow "silent xvfb godot"
check "$(decide "godot --headless --path $outside")" pass "godot on an outside project"
check "$(decide 'cargo test --workspace')" allow "cargo test"
check "$(decide 'cargo install ripgrep')" pass "cargo install"
check "$(decide 'npm run lint')" allow "npm run"
check "$(decide 'npm install left-pad')" pass "npm install"

# Git
check "$(decide 'git status && git diff --stat')" allow "git reads"
check "$(decide 'git add -A && git commit -m "x: y"')" allow "git commit"
check "$(decide 'git rebase main')" allow "git rebase"
check "$(decide 'git push')" pass "git push"
check "$(decide 'git push origin main')" pass "git push with args"
check "$(decide 'git clean -fd')" pass "git clean"
check "$(decide 'git reset --hard HEAD~1')" pass "git reset --hard"
check "$(decide 'git reset HEAD~1')" allow "git reset (mixed)"
check "$(decide 'git checkout -f main')" pass "git checkout -f"
check "$(decide 'git restore x')" pass "git restore"
check "$(decide 'git stash drop')" pass "git stash drop"
check "$(decide 'git branch -D topic')" pass "git branch -D"
check "$(decide 'git rebase -x "make" main')" pass "git rebase --exec"
check "$(decide 'git -c core.pager=x log')" pass "git -c"
check "$(decide 'git config user.name x')" pass "git config write"
check "$(decide 'git config --get user.name')" allow "git config read"
check "$(decide "git -C $outside status")" pass "git -C outside the repo"
check "$(decide 'git --no-pager log -1')" allow "git global flag"

# Scope
check "$(decide 'ls' "$outside")" pass "cwd outside any git repo"
check "$(decide 'rm x' "$other")" pass "cwd in a repo outside the workspace"
check "$(jq -nc --arg r "$repo" '{toolCall: {name: "view_file", args: {CommandLine: "ls", Cwd: $r}},
  workspacePaths: [$r]}' | "$hook")" "" "non-command tool"
check "$(echo 'not json' | "$hook"; echo "rc=$?")" "rc=0" "bad input exits 0"

exit "$fail"
