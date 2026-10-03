```
sudo apt install tmux vim fzf ripgrep git gh jq
gh auth login

cd ~
gh repo clone tjs0/dotfiles

ln -s ~/dotfiles/.sp .sp
ln -s ~/dotfiles/.vimrc .vimrc
ln -s ~/dotfiles/.tmux.conf .tmux.conf
ln -s ~/dotfiles/.gitconfig .gitconfig
ln -s ~/dotfiles/.bin .bin
ln -s ~/dotfiles/.gitignore_global .gitignore_global
./dotfiles/tmux_plugin_setup.sh
./dotfiles/vim_plugin_setup.sh
```

Symlink the agent skills into Claude Code, Codex, and Antigravity (see
[Agent skills](#agent-skills) for details):
```
for root in ~/.claude/skills ~/.codex/skills ~/.gemini/config/skills; do
  mkdir -p "$root"
  for d in ~/dotfiles/agent-skills/*/; do
    ln -s "$d" "$root/$(basename "$d")"
  done
done
```

Symlink the global agent instructions (see [Agent global instructions](#agent-global-instructions)):
```
ln -s ~/dotfiles/claude-config/CLAUDE.md ~/.claude/CLAUDE.md
~/.bin/codex-agents-md
mkdir -p ~/.gemini/config
ln -s ~/dotfiles/agents/AGENTS.md ~/.gemini/config/AGENTS.md
```

Add to end of .bashrc
```
source ~/.sp
export PATH="$HOME/.bin:$PATH"
```

Set up Neovim as in [Neovim](#neovim) and Herdr as in [Herdr](#herdr). Open
items and what's next live in `docs/TODO.md`.

## Neovim

Neovim is the primary editor (`EDITOR`, `v`); `.vimrc` stays as a fallback.
`nvim/` is the whole config directory, symlinked into place. Install the
release AppImage, since `vim.pack` needs Neovim 0.12 and apt ships 0.11:

```
curl -fLo ~/tool/nvim.appimage https://github.com/neovim/neovim/releases/download/v0.12.5/nvim-linux-x86_64.appimage
chmod +x ~/tool/nvim.appimage
ln -s ~/tool/nvim.appimage ~/.local/bin/nvim
ln -s ~/dotfiles/nvim ~/.config/nvim
```

The first `nvim` start installs the plugins at the revisions in
`nvim/nvim-pack-lock.json`. Update them with `:lua vim.pack.update()`, review,
`:write` to apply, and commit the lockfile.

Coming from `.vimrc`: Neovim's defaults cover vim-sensible, nerdcommenter
(`gc`, `gcc`), most of vim-unimpaired (`[q ]q`, `[b ]b`, `[<Space>`), and the
visual `*` / `#` search. Undo history lives in `~/.local/state/nvim/undo/`.
nvim-tree replaces NERDTree (`<Leader>nt`, `<Leader>nf`), fzf-lua replaces
fzf.vim (`<C-p>`), and rust.vim is dropped for Neovim's bundled Rust
filetype support. With no Nerd Font installed, plugin icons are off.

`<C-h/j/k/l>` moves between splits and across into Herdr panes; see
[Herdr navigation](#herdr-navigation).

## Worktree shortcuts

Spin up parallel `claude` sessions in isolated git worktrees from tmux:

- `prefix + f` — prompt for a name (pre-filled with a default), create a worktree
  at `<repo>/.worktrees/<name>` off the current commit, open a new window in it,
  and run `claude`. The window title shows the worktree name automatically.
- `prefix + g` — confirm, then remove the current window's worktree and close the
  window. The branch and its commits are left intact. Refuses only if there are
  uncommitted changes (staged or unstaged).

To force removal of a dirty worktree, run it manually:

```
wt-clean --force <worktree-path>
```

Worktree dirs (`.worktrees/`) are git-ignored via the global excludes file.

## Claude status in tmux

The `.bin/claude-tmux-*` scripts surface Claude Code status in tmux:

- A per-pane **state ball** in the window name — 🟢 running, 🟡 waiting for you
  (unread), ⚪ idle (read). One ball per Claude pane, so a split window can read
  `2:dotfiles* 🟢🟡`.
- **Context + rate limits** in `status-right` — `ctx 42% │ 5h 18% (3h12m) │
  7d 61% (4d)` for the Claude session in the active pane (5h/7d appear on
  Pro/Max plans after the first response).

The `Stop` hook reports `done` rather than `waiting`: `claude-tmux-state` checks
whether the session still has background tasks running (`bg_tasks_running`): a
shell or monitor whose `*.output` fd is still held open, or a background agent
(its `*.output` is a symlink to the subagent transcript) whose last assistant
entry hasn't ended its turn. If it does, the harness will auto-resume the turn on
its own, so the ball stays 🟢 instead of asking for attention it doesn't need.

The `.tmux.conf` wiring lives in this repo. The Claude side lives in
`~/.claude/settings.json` (machine-local, not tracked here) — reproduce it with:

```json
  "statusLine": {
    "type": "command",
    "command": "$HOME/.bin/claude-tmux-status"
  },
  "hooks": {
    "SessionStart":     [ { "matcher": "startup|resume", "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state idle" } ] } ],
    "UserPromptSubmit": [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state running" } ] } ],
    "PostToolUse":      [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state running" } ] } ],
    "Stop":             [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state done" } ] } ],
    "Notification":     [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state waiting" } ] } ],
    "SessionEnd":       [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state clear" } ] } ]
  }
```

## Agent Godot guard

`.bin/agent-godot-guard` is a `PreToolUse` hook on shell commands that stops an
agent from launching Godot on the real display or with audio, so agent
screenshot and visual-check runs never pop up a window or play game music
while you work. It denies any `godot` launch that is not either `--headless` or
`xvfb-run ... godot --audio-driver Dummy ...`, and the denial tells the agent
the right form. Xvfb alone hides the window but still plays sound;
`--headless` implies the dummy audio driver. Heredoc bodies and scripts that
launch Godot internally are not inspected. `tests/agent-godot-guard-test.sh`
covers both hook protocols.

Claude Code and Codex share a hook protocol (`tool_input.command` in,
`hookSpecificOutput.permissionDecision` out); Antigravity sends
`toolCall.args.CommandLine` and takes `{"decision": "deny"}`. The script
detects which one it got. Wire it up in each tool's machine-local config.

`~/.claude/settings.json`:

```json
    "PreToolUse": [ { "matcher": "Bash", "hooks": [ { "type": "command", "command": "$HOME/.bin/agent-godot-guard" } ] } ]
```

`~/.codex/hooks.json`, under `"hooks"`. Codex runs a new or changed hook only
after you trust it in the TUI (`/hooks`):

```json
    "PreToolUse": [ { "matcher": "^Bash$", "hooks": [ { "type": "command", "command": "$HOME/.bin/agent-godot-guard", "timeout": 10 } ] } ]
```

`~/.gemini/config/hooks.json`, as a top-level named hook:

```json
  "godot-guard": { "PreToolUse": [ { "matcher": "run_command", "hooks": [ { "type": "command", "command": "~/.bin/agent-godot-guard", "timeout": 10 } ] } ] }
```

The shell parsing lives in `.bin/agent_shell.py`, shared with the command
approver below.

## Agent command approver

`.bin/agent-approve` is an Antigravity `PreToolUse` hook that approves shell
commands git history protects, so agy stops asking about them. It answers
`{"decision": "allow"}` when every simple command in the line, after
`timeout`, `env`, `nice`, `nohup`, `time`, `stdbuf` and `xvfb-run` are
stripped, is one of:

- a read-only command from its list (`cat`, `grep`, `rg`, `find`, `jq`, `ps`
  and so on). Flags that write or execute are refused or have their output
  file checked: `find -exec` and `-delete`, `sed`'s `e` and `w`, `awk`
  options and programs with `system`, pipes, redirects or `@include`,
  `rg --pre`, `fd --exec`, `sort -o`. Pagers and manuals (`man`, `less`,
  `info`) take no flags at all. `xargs` passes only when its command does.
- `git`, except what destroys history, discards uncommitted work or pushes:
  `push`, `clean`, `restore`, `update-ref`, `reset --hard`, `checkout -f`,
  `checkout` of paths, `rm -f`, `branch -D`, `stash drop`, `rebase --exec`
  and others, plus `git -c`, `--upload-pack` and `git config` writes. Long
  options count when abbreviated, as git accepts them (`--har`). `fetch` and
  `pull` pass.
- a write (`rm`, `mv`, `cp`, `install`, `mkdir`, `touch`, `ln`, `chmod`,
  `tee`, `sed -i`, output redirects) whose every path resolves, symlinks
  followed, inside the repo and outside `.git`. For `mv`, `cp`, `install`,
  `mkdir`, `tee` and redirects, `/tmp`, `/dev/null`, agy's artifact directory
  `~/.local/state/agent-handoffs/` and `~/.local/state/agent-afk-logs/`
  (`STATE_DIRS`) also count. Untracked and ignored files in the repo
  count too, though git cannot bring them back. The repo root itself does
  not (`rm -rf .`), but a glob directly under it can (`rm -rf *`): a glob
  counts when every current match, symlinks followed, is inside the repo.
  `ln -s` checks its target from the link's directory, where it resolves.
- an executable inside the repo, an interpreter running a script inside the
  repo, or a build tool's build, test or format subcommand (`make`,
  `cargo test`, `go test`, `npm run`, `pytest`, `gdformat`, `blender`, Godot
  launches the guard above would allow). Interpreters take only flags from a short
  list that neither runs inline code nor loads code from elsewhere
  (`python3 -u`, `bash -euo pipefail`); `python3 -m` only for `pytest` and
  `unittest`. `make` takes no `--eval`, `-f -` or variable overrides, `go` no
  `pkg@version` or `-exec`, `cargo` no `--config`, `blender` no
  `--python-expr` or `--python-console`.

For git, build tools and writes, every path-like argument, option values
included (`--output=x`, `-o x`, `-sC../x`), must resolve inside the repo.

The repo is the git work tree containing the command's `Cwd`, and it must
lie inside one of the session's workspace paths or `~/dotfiles`
(`EXTRA_WORKSPACES`). A `cd` in the line moves the
directory later paths resolve against; once it leaves the repo, only
read-only commands pass. Anything the hook cannot see through
gets no answer: `$` expansion outside single quotes, command or process
substitution, an unquoted heredoc that expands, a quoted string spanning
lines, inline code (`python3 -c`, `bash -c`), `env -S`, an operator it does
not know. The hook never denies; when it does not approve, agy's own
permission rules decide, so the `git push` ask rule still applies. The
approval reason starts with `agent-approve:` and names the rule.
`tests/agent-approve-test.sh` covers each rule against a scratch repo.

An approval does not let a command leave the sandbox: agy asks before every
unsandboxed run that its own `command(...)` allow rules do not cover, whatever
the hook answered. When every simple command in the line matches one of those
rules in `~/.gemini/antigravity-cli/settings.json` (whole leading words for a
prefix rule, the whole command for `regex:`, after a leading `timeout`), the
approval also sets `"overwrite": {"BypassSandbox": true}`, so a `git commit`
skips its doomed sandboxed attempt. Any other approved line runs in the
sandbox; escalating it would turn a silent sandboxed run into a prompt.

`~/.gemini/config/hooks.json`, as a top-level named hook:

```json
  "approve": { "PreToolUse": [ { "matcher": "run_command", "hooks": [ { "type": "command", "command": "~/.bin/agent-approve", "timeout": 10 } ] } ] }
```

## timeout wrapper

`.bin/timeout` execs GNU `gnutimeout` when installed, else `/usr/bin/timeout`.
Ubuntu's default `timeout` is the uutils one, which re-raises a crashed
child's signal without disabling core dumps, so an aborting or segfaulting
command run under it crashes `timeout` too and triggers an Apport desktop
popup. GNU `timeout` turns off its own core dumps first. Needs `~/.bin` on
`PATH` ahead of `/usr/bin` (the `.bashrc` line above).

## Agent skills

Custom skills are tracked here under `agent-skills/`, one directory per skill
(each with a `SKILL.md`). Claude Code, Codex, and Antigravity share the
`SKILL.md` format and discover skills from `~/.claude/skills/`,
`~/.codex/skills/`, and `~/.gemini/config/skills/` respectively, so each skill
is symlinked into all three rather than copied: edit it here, and the change
is live immediately. Keep skill text tool-neutral (no Claude-only tool names
or paths) so it reads right in every agent.

Symlink them all with the loop in the setup block above, or one at a time:

```
ln -s ~/dotfiles/agent-skills/<name> ~/.claude/skills/<name>
```

Current skills:

- `afk` -- work autonomously without asking for input while I'm away. Logs
  to `~/.local/state/agent-afk-logs/`.
- `handoff-save` -- reach a safe stopping point fast, commit finished work, and
  write a handoff file to `~/.local/state/agent-handoffs/` before powering off.
- `handoff-resume` -- after a restart, find the newest handoff for the current
  directory, check it against git, and continue from its next step. A handoff
  saved in one agent resumes in any of them.

`afk` and the handoff skills are user-invoked: `/afk` in Claude Code and
Antigravity; in Codex, ask for the skill by name ("use the afk skill").
`disable-model-invocation: true` hides them from the model in Claude Code and
Antigravity. Codex shows them to the model, so their descriptions say "Use
only when the user invokes".

Superpowers comes from each tool's own plugin system: the Claude plugin
marketplace, `/plugins` in the Codex TUI, and
`agy plugin install https://github.com/obra/superpowers`. Codex loads
marketplace plugins only in the interactive TUI; `codex exec` sees the
`~/.codex/skills/` skills but not plugin skills.

Antigravity loads the plugin's skills but not its bootstrap: agy rejects the
plugin's Claude-format `hooks.json` ("command hook must specify 'command'",
obra/superpowers#2247) and has no `SessionStart` event. Until upstream fixes
that, `.bin/agy-superpowers-rules` stands in for it by generating a local
plugin, `~/.gemini/config/plugins/superpowers-bootstrap/`, whose
`rules/AGENTS.md` inlines the installed `using-superpowers` skill and its
`references/antigravity-tools.md`. A plugin's `rules/AGENTS.md` is an always-on
rule that never shows in the conversation. agy does not expand `@path`
includes there and loads no other file from `rules/`, hence the inlining. Run
it after installing or reinstalling superpowers, then restart agy (a new plugin
directory is discovered only at startup). `tests/agy-superpowers-rules-test.sh`
covers it.

## Agent global instructions

`agents/AGENTS.md` holds the user-level instructions shared by Claude Code,
Codex, and Antigravity (`agy`). It stays agent-neutral: a rule that names one
agent's models, tools, or parameters goes in that agent's own file.

- Claude Code: `claude-config/CLAUDE.md`, symlinked to `~/.claude/CLAUDE.md`,
  imports the shared file with `@~/dotfiles/agents/AGENTS.md` and adds the
  Claude-only rules.
- Codex: reads one global `~/.codex/AGENTS.md` and expands no `@path`
  includes, so `.bin/codex-agents-md` generates that file from the shared file
  followed by `codex-config/AGENTS.md`. Rerun it after editing either.
  `tests/codex-agents-md-test.sh` covers it.
- Antigravity: `~/.gemini/config/AGENTS.md` is a symlink to the shared file.

## Codex and Antigravity

Claude Code is the primary agent; Codex and Antigravity get the same
instructions, skills, and Godot guard through the sections above. Their
machine-local config (`~/.codex/config.toml`, `~/.codex/hooks.json`,
`~/.gemini/antigravity-cli/settings.json`, `~/.gemini/config/hooks.json`) is
not tracked here: Codex writes per-machine trust state and hook hashes into
`config.toml`.

Context7 docs lookup, which Claude gets from its plugin, is a plain remote MCP
server. It works without logging in, at lower rate limits:

```
codex mcp add context7 --url https://mcp.context7.com/mcp
agy mcp add context7 https://mcp.context7.com/mcp
```

Permissions closest to Claude's auto mode. Codex, at the top of
`~/.codex/config.toml` (an AI reviewer approves low- and medium-risk
escalations out of the workspace sandbox):

```toml
approval_policy = "on-request"
sandbox_mode = "workspace-write"
approvals_reviewer = "auto_review"
```

Antigravity, in `~/.gemini/antigravity-cli/settings.json`:

```json
  "toolPermission": "proceed-in-sandbox",
  "enableTerminalSandbox": true,
  "sandboxAllowNetwork": true,
  "agentMode": "accept-edits",
  "permissions": {
    "ask": [ "command(git push)" ],
    "allow": [
      "command(git)",
      "command(godot)",
      "command(gdformat)",
      "command(gdlint)",
      "command(timeout)",
      "command(xvfb-run)",
      "command(scripts/test.sh)",
      "command(./scripts/test.sh)",
      "command(cd)",
      "command(ls)",
      "command(grep)",
      "command(python3)",
      "read_file(/home/tyler/.local/state/agent-handoffs)",
      "write_file(/home/tyler/.local/state/agent-handoffs)",
      "read_file(/home/tyler/.local/state/agent-afk-logs)",
      "write_file(/home/tyler/.local/state/agent-afk-logs)"
    ]
  }
```

- `proceed-in-sandbox` auto-approves commands that run in the terminal
  sandbox and asks only when the agent wants to bypass it. The default,
  `request-review`, asks for every command.
- `enableTerminalSandbox` turns the sandbox on. Without it,
  `proceed-in-sandbox` has nothing to run commands in and every command asks.
- `sandboxAllowNetwork`: the sandbox blocks network by default, so `curl`,
  package installs and `git fetch` would each ask for a bypass.
- `agentMode` is the persisted startup mode (`default`, `accept-edits`,
  `plan`; also `/config` or `--mode`). `accept-edits` auto-approves file
  edits. In `default` mode the sandbox mounts the workspace read-only, so any
  command that writes there fails and asks for a bypass.
- Inside the sandbox, `.git`, `~/.config` and `~/.ssh` are read-only; `/tmp`,
  `~/.cache`, `~/.npm`, `~/.cargo` and `~/.rustup` are writable.
- Rules take the form `action(target)`, `command(...)` matches by prefix, and
  precedence is deny, then ask, then allow.
- `read_file(<absolute path>)` and `write_file(<absolute path>)` cover agy's
  own file tools under that directory; the handoff and `afk` skills write
  there, outside any workspace. Shell moves there (`handoff-resume` retiring a file to
  `done/`) need the command approver.
- A `command(...)` allow rule runs the command outside the sandbox without
  asking. `.git` is read-only in the sandbox, so without `command(git)` every
  commit, rebase or checkout asks for a bypass; the ask rule still catches
  `git push`. Godot runs, including the test gates, also ask for a bypass in
  the sandbox, so the Godot entry points and the project scripts are allowed.
  The snippet shows one script; list each project script (`test`, `lint`,
  `mutate`, `sim`, under `scripts/` and `tools/`) both with and without the
  leading `./`, and the everyday read-only and file commands the agent chains
  with them.
- agy strips a leading `timeout` and judges the command it wraps, so
  `command(timeout)` does not approve `timeout 60s ./scripts/test.sh`; the
  script needs its own rule. The Godot guard hook still sees every
  `run_command`.
- Use plain prefix rules for scripts. A `regex:` rule such as
  `command(regex:\./scripts/test\.sh)` still asked for
  `./scripts/test.sh tests/foo_test.gd`.
- Each part of a chained command is checked separately, so
  `cd x && ./scripts/test.sh` asks unless `cd` is allowed too.
- At a prompt, approve once rather than "allow always" for a script: agy pins
  that rule to the exact arguments, so it never matches again. Add the
  general prefix rule to `settings.json` instead.

`agy -p "/config"` prints every effective setting, which catches a misspelled
key. `agy -p` cannot prompt: anything that needs approval is denied, and
allow rules do not apply in print mode.


## Herdr

[Herdr](https://herdr.dev/) is the primary multiplexer. tmux stays set up as a
fallback, and the tmux sections above still apply to it. `herdr/config.toml`
is symlinked into place:

```
mkdir -p ~/.config/herdr
ln -s ~/dotfiles/herdr/config.toml ~/.config/herdr/config.toml
herdr integration install claude
~/.bin/herdr-claude-manifest
```

Validate edits with `herdr config check` and apply them with `prefix+shift+r`
or `herdr server reload-config`.

### Keys, coming from tmux

The prefix is `C-Space`, as in tmux. `prefix+?` lists every binding live.

| tmux | Herdr |
| --- | --- |
| `prefix C-Space` copy mode | `prefix+[`, with vi keys (`v`, `y`, `/`). Pressing the prefix twice sends a literal `C-Space`. |
| `prefix l` / `prefix L` last window / session | `prefix+tab`: last pane, across tabs and workspaces |
| `prefix n` / `prefix p` next / previous window | `prefix+n` / `prefix+p` tab, `prefix+ctrl+n` / `prefix+ctrl+p` workspace, `prefix+a` / `prefix+shift+a` agent (the agent panel sorts by priority, agents needing input first) |
| `prefix P` / `prefix N` swap window | `alt+shift+left` / `alt+shift+right` |
| `prefix "` / `prefix %` split | `prefix+minus` (below) / `prefix+v` (right) |
| `prefix c` new window | `prefix+c` new tab |
| `prefix s` session tree | `prefix+w` navigate mode (`j`/`k` move through workspaces, `ctrl+h/j/k/l` between panes), or `prefix+g` to go to any pane (`b`/`w`/`i`/`d` filter blocked/working/idle/done) |
| vim-tmux-navigator `C-h/j/k/l` | `C-h/j/k/l` via vim-herdr-navigation, see below; `prefix+h/j/k/l` also moves between panes |
| `prefix f` / `prefix g` worktrees | `prefix+f` / `prefix+shift+f`, see below |
| tmux-jump | none; copy-mode `/` search is closest |
| tmux-yank | built in: copy mode and mouse selection copy to the clipboard |

`prefix+s` opens Herdr's settings and `prefix+q` detaches.

### Herdr navigation

[vim-herdr-navigation](https://github.com/paulbkim-dev/vim-herdr-navigation)
is vim-tmux-navigator for Herdr. `C-h/j/k/l` moves between Herdr panes; when
the focused pane runs Vim or Neovim, the key goes to the editor instead, which
moves between its splits and crosses into the neighboring Herdr pane at an
edge. Install the plugin pinned (`--ref` takes a full commit hash, not a short
one):

```
herdr plugin install paulbkim-dev/vim-herdr-navigation --ref 79679dacc791f70fc34de8b29a3cf9706c0f5b2f -y
```

`herdr/config.toml` binds the keys to its actions. The Neovim side is vendored
as `nvim/after/plugin/herdr-nav.lua` at the same commit; bump both together.
It falls back to vim-tmux-navigator inside tmux. Plain Vim gets no Herdr
crossing.

In non-editor panes the bindings shadow the shell's `C-l` (clear) and `C-k`
(kill line), as vim-tmux-navigator does in tmux.

### Worktrees in Herdr

- `prefix+f` opens a popup asking for a name, pre-filled by `wt-suggest-name`.
  `herdr-wt-new` then creates `<repo>/.worktrees/<name>` off the focused pane's
  commit, opens it as a workspace grouped under the repo in the sidebar, and
  starts `claude`. When `claude` exits, the pane stays open at a shell.
- `prefix+shift+f` confirms, then `herdr-wt-clean` removes the focused
  worktree workspace's checkout and closes the workspace. The branch and its
  commits are left intact. Refuses if there are modified or untracked files;
  force with `herdr worktree remove --workspace <id> --force`.

Herdr's built-in `new_worktree` binding is unbound in the config: it puts
checkouts under `[worktrees] directory`, a single global root, so it cannot
keep them repo-local. The scripts pass an explicit `--path` instead.

### Claude status in Herdr

The sidebar shows each agent as blocked, working, done, or idle, rolls that up
to tabs and workspaces, and keeps done visible until the pane is viewed. That
covers what `claude-tmux-balls` and the read-latch do in tmux. Herdr reads
Claude's state off the screen; the `claude` integration only adds session
restore after a server restart.

A turn that ends with background shells still running stays working, as in
tmux. Herdr's Claude manifest has no rule for that, so
`herdr/claude-detection-extra.toml` adds one that reads the footer's live shell
count. A local override replaces the whole manifest, so `herdr-claude-manifest`
builds `~/.config/herdr/agent-detection/claude.toml` from the cached remote
manifest plus those rules and reloads the server. Rerun it when
`herdr server agent-manifests` shows a remote version newer than the active
override. `tests/herdr-claude-manifest-test.sh` checks the build and, against
the live server, the rule. Check a pane with `herdr agent explain <pane>`.
Reporting state from Claude's hooks (`herdr pane report-agent`) would replace
screen detection outright, losing Herdr's blocked-prompt rules, so the fix
stays a screen rule.

Context and rate limits carry over through `claude-tmux-status`. Inside Herdr
it writes the pane's metrics to `~/.cache/claude-herdr/<pane-id>` and reports a
`$ctx` pane token. `herdr-tab-right` renders the focused pane's file in
`tab_bar_right`, and each Claude row in the agent sidebar shows its own ctx.
The `SessionEnd` hook's `claude-tmux-state clear` removes the file. The other
tmux hooks do nothing outside tmux, so the Claude settings serve both.

### Agent rate limits in Herdr

`agent-limits` prints each agent's account-wide 5h and weekly usage. On a Codex
or agy pane, `herdr-tab-right` shows that agent's limits in the tab bar, and
`prefix+u` opens a popup listing Claude, Codex and both agy model groups.

- Codex writes `rate_limits` into each session's rollout JSONL under
  `~/.codex/sessions` on every turn, so its numbers are as fresh as the last
  Codex turn.
- agy answers `agy -p /usage --output-format json` without an agent turn or
  quota spend. `agent-limits` caches the reply in
  `~/.cache/agent-limits/agy.json` and refreshes it in the background once it
  is a minute old, so the once-a-second tab bar never waits on agy.
- Claude's line comes from the newest `~/.cache/claude-herdr` metrics file.

A window whose reset time has passed shows `0%`. `tests/agent-limits-test.sh`
covers the parsing and the tab-bar dispatch.
