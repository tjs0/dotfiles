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
home="$tmp/home"
handoffs="$home/.local/state/agent-handoffs"
mkdir -p "$repo/scripts" "$repo/sub" "$outside" "$other" "$handoffs"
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
    workspacePaths: [$ws], artifactDirectoryPath: "/nonexistent/artifacts"}' | HOME="$home" "$hook")"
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
check "$(decide "sed -n '/where/p' f")" allow "read-only sed"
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
check "$(decide 'mkdir -p ~/.local/state/agent-handoffs/done')" allow "mkdir in handoffs"
check "$(decide 'mv ~/.local/state/agent-handoffs/a.md ~/.local/state/agent-handoffs/done/')" allow "mv within handoffs"
check "$(decide "mv \"$handoffs/a.md\" \"$handoffs/done/\"")" allow "mv within handoffs, absolute"
check "$(decide 'cat > ~/.local/state/agent-handoffs/a.md <<'"'EOF'"'
x
EOF')" allow "heredoc into handoffs"
check "$(decide 'mv ~/.local/state/agent-handoffs/a.md ~/x')" pass "mv out of handoffs"
check "$(decide 'mv ~/.local/state/agent-handoffs/../x.md ~/.local/state/agent-handoffs/')" pass "mv from beside handoffs"
check "$(decide 'rm ~/.local/state/agent-handoffs/a.md')" pass "rm in handoffs"
check "$(decide 'mkdir -p ~/.local/state/agent-afk-logs')" allow "mkdir afk logs"
check "$(decide 'cat > ~/.local/state/agent-afk-logs/a.md <<'"'EOF'"'
# AFK
EOF')" allow "heredoc into afk logs"
check "$(decide 'tee -a ~/.local/state/agent-afk-logs/a.md')" allow "tee into afk logs"
check "$(decide 'rm ~/.local/state/agent-afk-logs/a.md')" pass "rm in afk logs"
check "$(decide 'mv ~root/.local/state/agent-handoffs/a ~/.local/state/agent-handoffs/')" pass "another user's tilde"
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
check "$(decide 'blender --background --factory-startup --python-exit-code 1 --python tool.py -- .')" allow "blender inside repo"
check "$(decide 'blender --version')" allow "blender version"
check "$(decide \"blender --python $outside/tool.py\")" pass "blender outside repo"
check "$(decide 'blender --background --python-expr "import os"')" pass "blender inline python"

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

# Bypasses found in review
check "$(decide 'echo a#b; rm -rf ../outside')" pass "mid-word # is not a comment"
check "$(decide 'git log --format=%h#; rm -rf ../outside')" pass "mid-word # after git"
check "$(decide 'ls # rm -rf ../outside')" allow "word-start # is a comment"
check "$(decide "ls # it's fine")" allow "apostrophe inside a comment"
check "$(decide 'cp -t.. a.txt')" pass "cp -t glued without a slash"
check "$(decide "env -vS 'rm -rf ../outside'")" pass "env -S bundled"
check "$(decide "env -iS'rm -rf ../outside'")" pass "env -S glued"
check "$(decide "env --split-string='rm -rf ../outside'")" pass "env --split-string"
check "$(decide 'cd -@ sub')" pass "cd with an option"
check "$(decide "'rm -rf ../outside'")" pass "command word with spaces"
check "$(decide "python3 -Ic 'import os'")" pass "python bundled -c"
check "$(decide 'python3 -O -c 1')" pass "python -c after a flag"
check "$(decide "perl -ne 'unlink' a.txt")" pass "perl -ne"
check "$(decide 'node -pe 1')" pass "node -pe"
check "$(decide 'node --import=../outside/x.mjs a.js')" pass "node --import"
check "$(decide 'perl -I../outside -MFoo a.pl')" pass "perl -I/-M"
check "$(decide 'ruby -S x')" pass "ruby -S"
check "$(decide 'bash --rcfile ../outside/rc tool.sh')" pass "bash --rcfile"
check "$(decide 'bash -euo pipefail scripts/test.sh')" allow "bash -euo pipefail"
check "$(decide "sed '/h/Ie touch x' f")" pass "sed e after an address modifier"
check "$(decide "sed '\$!e touch x' f")" pass "sed e after !"
check "$(decide "sed '1!w ../outside/f' f")" pass "sed w after !"
check "$(decide 'sed -n w../outside/f f')" pass "sed w glued"
check "$(decide "sed 'y/a/b/;W../outside/f' f")" pass "sed W after y"
check "$(decide "make --eval='all:;@rm -rf ../outside'")" pass "make --eval"
check "$(decide 'make -f -')" pass "make -f -"
check "$(decide 'make -f-')" pass "make -f- glued"
check "$(decide 'make SHELL=../outside/x')" pass "make variable override"
check "$(decide 'make -C sub test')" allow "make -C inside"
check "$(decide 'pytest ../outside')" pass "pytest outside"
check "$(decide 'go run example.com/x@latest')" pass "go run a download"
check "$(decide 'go test -exec ../outside/x ./...')" pass "go test -exec"
check "$(decide 'go build -o ../outside/bin')" pass "go build -o outside"
check "$(decide 'cargo run --manifest-path ../outside/Cargo.toml')" pass "cargo manifest outside"
check "$(decide 'cargo build --target-dir=../outside/t')" pass "cargo target outside"
check "$(decide 'cargo --config=target.x.runner=sh test')" pass "cargo --config"
check "$(decide 'npm run x --prefix ../outside')" pass "npm --prefix outside"
check "$(decide 'gdformat ../outside/x.gd')" pass "gdformat outside"
check "$(decide 'rm -rf sub/*/../../../outside')" pass "glob then .."
check "$(decide 'rm -rf *.tmp')" allow "glob at the repo root"
check "$(decide 'touch *')" pass "glob matching a symlink out of the repo"
check "$(decide 'cp -t../outside a.txt')" pass "cp -t glued"
check "$(decide 'install -m 755 a.txt bin/a')" allow "install inside"
check "$(decide 'man -P "rm x" ls')" pass "man -P"
check "$(decide 'sort --compress-program=../outside/evil f')" pass "sort --compress-program"
check "$(decide 'gawk -E ../outside/p.awk')" pass "gawk -E"
check "$(decide "gawk '@include \"../outside/p\"'")" pass "gawk @include"
check "$(decide 'uniq -c a.txt ../outside/f')" pass "uniq output outside"
check "$(decide 'tree --output ../outside/f')" pass "tree --output outside"
check "$(decide 'shuf -o ../outside/f a.txt')" pass "shuf -o outside"
check "$(decide 'iconv -f utf8 -t ascii -o ../outside/f a.txt')" pass "iconv -o outside"
check "$(decide 'journalctl --vacuum-size=1')" pass "journalctl --vacuum"
check "$(decide 'python3 -m compileall sub')" pass "python -m compileall"
check "$(decide 'python3 -m pytest ../outside')" pass "python -m pytest outside"
check "$(decide 'command time -o ../outside/f true')" pass "time -o outside"
check "$(decide 'xvfb-run -e ../outside/f true')" pass "xvfb-run -e outside"
check "$(decide 'git fetch --upload-pack="touch x" origin')" pass "git fetch --upload-pack"
check "$(decide 'git fetch origin')" allow "git fetch"
check "$(decide 'git log --output=../outside/f')" pass "git log --output outside"
check "$(decide 'git worktree add ../outside/wt')" pass "git worktree add outside"
check "$(decide 'git worktree add .worktrees/x')" allow "git worktree add inside"
check "$(decide 'git archive -o ../outside/x.tar HEAD')" pass "git archive outside"
check "$(decide 'git format-patch -o ../outside HEAD~1')" pass "git format-patch outside"
check "$(decide 'git update-ref refs/heads/main 0000000000000000000000000000000000000000')" pass "git update-ref"
check "$(decide 'git branch -Df x')" pass "git branch -D bundled"
check "$(decide 'git checkout -- .')" pass "git checkout -- paths"
check "$(decide "git checkout -- 'gone.txt'")" pass "git checkout -- a missing path"
check "$(decide "git checkout '*.gd'")" pass "git checkout a pathspec glob"
check "$(decide 'git checkout sub')" pass "git checkout an existing path"
check "$(decide 'git checkout -b topic')" allow "git checkout -b"
check "$(decide 'git rm -rf .')" pass "git rm -f"
check "$(decide 'git commit -m "fix: a/b"')" allow "git commit message with a slash"
check "$(decide '(ls)>../outside/f')" pass "unknown operator token"
check "$(decide 'file -C -m x')" pass "file -C"
check "$(decide 'less +!rm x')" pass "less +command"

# Bypasses found in the second review
check "$(decide 'cd ../outside && make')" pass "build tool after cd out"
check "$(decide 'cd .. && gdformat outside')" pass "formatter after cd out"
check "$(decide 'cd ../outside && git stash')" pass "git after cd out"
check "$(decide 'cd ../outside && ls')" allow "read after cd out"
check "$(decide 'git reset --har')" pass "git abbreviated --hard"
check "$(decide 'git rebase --exe "touch x" HEAD~1')" pass "git abbreviated --exec"
check "$(decide 'git fetch --upload-pac="touch x" origin')" pass "git abbreviated --upload-pack"
check "$(decide 'git gc --prun=now')" pass "git abbreviated --prune"
check "$(decide "sed -n '\\,/*,e echo x/' a.txt")" pass "sed custom-delimiter address hides e"
check "$(decide "sed -n '\\,/*,w ../outside/w1' a.txt")" pass "sed custom-delimiter address hides w"
check "$(decide "sed 's/a/[/;e touch x;]/' f")" pass "sed bracket in replacement is literal"
check "$(decide "sed '/[/]/e touch x/' f")" pass "sed bracket in address regex"
check "$(decide "sed ':a;e touch x' f")" pass "sed label ends at a semicolon"
check "$(decide "sed ':a;N;\$!ba;s/\\n/ /g' f")" allow "sed loop with labels"
check "$(decide "sed '1a hello world' f")" allow "sed append text"
check "$(decide 'cd sub && ln -s ../outside ../L')" pass "ln -s target from the link directory"
check "$(decide 'ln -s ../tool.py sub/t')" allow "ln -s target inside from the link directory"
check "$(decide 'rm -rf escape/*')" pass "glob under a symlink out of the repo"
check "$(decide 'make -sC..')" pass "make bundled -C"
check "$(decide 'make -sf../outside/Mk')" pass "make bundled -f"
check "$(decide 'git format-patch -ko../outside HEAD~1')" pass "git bundled -o"
check "$(decide 'cp -vt.. a.txt')" pass "cp bundled -t"
check "$(decide 'cp -vtescape a.txt')" pass "cp bundled -t through a symlink"
check "$(decide 'git config --unset core.hooksPath')" pass "git config --unset"
check "$(decide 'bash -o -c "echo hi"')" pass "bash -o swallowing -c"
check "$(decide 'bash -o -c tool.sh')" pass "bash -o value that is a flag"
check "$(decide 'bash -eu -o pipefail scripts/test.sh')" allow "bash -eu -o pipefail"

# A quoted ~ stays literal: a ./~ symlink out of the repo must not pass.
ln -s "$outside" "$repo/~"
check "$(decide "mv '~/.local/state/agent-handoffs/a' ~/.local/state/agent-handoffs/b")" pass "literal ~ dir escaping the repo"
rm "$repo/~"

# Scope
check "$(decide 'ls' "$outside")" pass "cwd outside any git repo"
check "$(decide 'rm x' "$other")" pass "cwd in a repo outside the workspace"
check "$(jq -nc --arg r "$repo" '{toolCall: {name: "view_file", args: {CommandLine: "ls", Cwd: $r}},
  workspacePaths: [$r]}' | "$hook")" "" "non-command tool"
check "$(echo 'not json' | "$hook"; echo "rc=$?")" "rc=0" "bad input exits 0"

# Extra workspaces: ~/dotfiles counts in every session.
git -C "$home" init -q dotfiles 2>/dev/null || { mkdir -p "$home/dotfiles"; git -C "$home/dotfiles" init -q; }
check "$(decide 'rm x' "$home/dotfiles")" allow "~/dotfiles outside the session workspace"

# Escalation: BypassSandbox only when agy's allow rules cover every command.
escalates() {
  jq -nc --arg c "$1" --arg r "$repo" '{toolCall: {name: "run_command", args: {CommandLine: $c, Cwd: $r}},
    workspacePaths: [$r]}' | HOME="$home" "$hook" | jq -r '.overwrite.BypassSandbox // false'
}
mkdir -p "$home/.gemini/antigravity-cli"
cat > "$home/.gemini/antigravity-cli/settings.json" <<'JSON'
{"permissions": {"allow": ["command(git)", "command(tail)", "command(ca)", "read_file(/x)",
  "command(regex:(\\./)?([\\w-][\\w.-]*/)*[\\w-][\\w.-]*\\.sh( .*)?)"]}}
JSON
check "$(escalates 'git commit -m x')" true "git escalates"
check "$(escalates 'timeout 60s scripts/test.sh a b 2>&1 | tail -5')" true "script via regex rule, timeout stripped"
check "$(escalates 'rm x')" false "write without an allow rule stays sandboxed"
check "$(escalates 'git add x && rm x')" false "one uncovered command keeps the line sandboxed"
check "$(escalates 'cat x')" false "prefix rule matches whole words"
check "$(escalates 'scripts/../escape.sh')" false "regex rule refuses .. segments"
rm "$home/.gemini/antigravity-cli/settings.json"
check "$(escalates 'git status')" false "no settings, no escalation"

exit "$fail"
