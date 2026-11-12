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

Install the agent skills into Claude Code, Codex, and Antigravity (see
[Agent skills](#agent-skills) for details):
```
claude plugin marketplace add tjs0/agent-handoff
claude plugin install agent-handoff@agent-handoff
codex plugin marketplace add tjs0/agent-handoff
codex plugin add agent-handoff@agent-handoff
agy plugin install https://github.com/tjs0/agent-handoff
```

Install the third-party skills for Claude Code, Codex and Antigravity, opt-in
only (see [Agent skills](#agent-skills)); rerun to update them:
```
~/.bin/agent-skills-sync
```

Symlink the global agent instructions (see [Agent global instructions](#agent-global-instructions)):
```
ln -s ~/dotfiles/claude-config/CLAUDE.md ~/.claude/CLAUDE.md
~/.bin/agents-md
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
fzf.vim (`<C-p>`), lualine replaces vim-airline (statusline and
buffer tabline), and rust.vim is dropped for Neovim's bundled Rust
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
- **Context + rate limits** in `status-right` — `ctx 42%  5h 18% 3h12m  7d
  61% 4d` for the Claude session in the active pane (5h/7d appear on
  Pro/Max plans after the first response).

The `Stop` hook reports `done` rather than `waiting`: `claude-tmux-state` checks
whether the session still has background tasks running (`bg_tasks_running`): a
shell or monitor whose `*.output` fd is still held open, or a background agent
(its `*.output` is a symlink to the subagent transcript) whose last assistant
entry hasn't ended its turn. If it does, the harness will auto-resume the turn on
its own, so the ball stays 🟢 instead of asking for attention it doesn't need.

The `.tmux.conf` wiring lives in this repo. The Claude side lives in
`~/.claude/settings.json` (machine-local, not tracked here). Reproduce it
with the following; the status line runs the herdr-agent-usage plugin's
script inside Herdr (see [Agent status in Herdr](#agent-status-in-herdr)) and
`claude-tmux-status` elsewhere:

```json
  "statusLine": {
    "type": "command",
    "command": "if [ \"${HERDR_ENV:-}\" = 1 ]; then exec \"$HOME/.config/herdr/plugins/config/agent-usage/bin/claude-statusline\"; else exec \"$HOME/.bin/claude-tmux-status\"; fi"
  },
  "hooks": {
    "SessionStart":     [ { "matcher": "startup|resume", "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state idle" } ] } ],
    "UserPromptSubmit": [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state running" } ] } ],
    "PostToolUse":      [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state running" } ] } ],
    "Stop":             [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state done" } ] } ],
    "Notification":     [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state waiting" } ] } ],
    "SessionEnd":       [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state clear" } ] },
                          { "hooks": [ { "type": "command", "command": "$HOME/.config/herdr/plugins/config/agent-usage/bin/claude-session-end" } ] } ]
  }
```

## Agent Godot guard

`.bin/agent-godot-guard` is a `PreToolUse` hook on shell commands that stops an
agent from launching Godot on the real display or with audio, so agent
screenshot and visual-check runs never pop up a window or play game music
while you work. It denies any Godot launch (`godot...`, `$GODOT`,
`$GODOT_BIN`) that is not either `--headless` or
`xvfb-run ... godot --display-driver x11 --audio-driver Dummy ...`, and the
denial tells the agent the right form. Xvfb alone still plays sound, and it
leaves `WAYLAND_DISPLAY` set, so a project whose display driver is Wayland
still opens a window unless `--display-driver x11` overrides it. `--headless`
implies `--display-driver headless --audio-driver Dummy`. Heredoc bodies and
scripts that launch Godot internally are not inspected; the
[agent audio mute](#agent-audio-mute) covers their sound. `tests/agent-godot-guard-test.sh`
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
approver and the background guard below.

## Agent audio mute

Agent shells point PulseAudio and PipeWire clients at sockets that do not
exist, so nothing an agent launches can reach the speakers: a Unity player
under `xvfb-run`, a Godot run started from a script, a browser. Unity's FMOD
then logs `FMOD failed to initialize any audio devices, running on emulated
software output with no sound` and runs normally. ALSA is covered too, since
its default device on Ubuntu is PipeWire's ALSA plugin. Your own terminals
are untouched. Unlike the Godot guard, this sees every child process, not
just the command line the agent typed.

`~/.claude/settings.json`:

```json
  "env": { "PULSE_SERVER": "unix:/nonexistent", "PIPEWIRE_REMOTE": "/nonexistent" }
```

## Agent background guard

`.bin/agent-bg-guard` is a Claude Code `PreToolUse` hook on `Bash` that denies
a `run_in_background` command unless every simple command in it runs under
`timeout` or is a short-lived one on its fixed list (`cd`, `echo`, `sleep`,
`tail` without `-f`, and the like). A background task notifies the agent only
when it exits, so an unbounded one that hangs leaves the agent waiting on a
notification that never comes. Unbounded wait loops (`until ...; do sleep 5;
done`) are the usual culprit, often polling with `pgrep -f "<string>"`, which
matches the loop's own command line and so never ends. Loops pass only when
wrapped whole: `timeout 20m bash -c 'until ...; done'`.

The hook denies with a reason the agent can act on, and the agent retries
with a fixed command; it never rewrites the command. Foreground calls pass
untouched, since the Bash tool's own timeout bounds them.
`tests/agent-bg-guard-test.sh` covers it. It reads Claude Code's
`run_in_background` field, so it is wired up for Claude Code only, in
`~/.claude/settings.json` next to the Godot guard:

```json
    "PreToolUse": [ { "matcher": "Bash", "hooks": [ { "type": "command", "command": "$HOME/.bin/agent-godot-guard" },
                                                    { "type": "command", "command": "$HOME/.bin/agent-bg-guard" } ] } ]
```

## Agent command approver

`.bin/agent-approve` is an Antigravity `PreToolUse` hook that approves shell
commands git history protects. Under `toolPermission: "request-review"` agy
ignores a hook's `allow` and still prompts, so the hook has no effect in that
mode; the allow rules in `antigravity/settings.json` are what skip prompts. It
answers `{"decision": "allow"}` when every simple command in the line, after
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

`~/.gemini/config/hooks.json`, as a top-level named hook:

```json
  "approve": { "PreToolUse": [ { "matcher": "run_command", "hooks": [ { "type": "command", "command": "~/.bin/agent-approve", "timeout": 10 } ] } ] }
```

How agy 1.3.1 treats a `PreToolUse` hook's decision for `run_command`, by
`toolPermission` (tested interactively in a trusted scratch repo; print mode
behaves the same):

| Hook answer | `request-review` | `always-proceed` |
|---|---|---|
| `allow` | prompts unless an allow rule covers it | runs, even over an ask rule |
| `ask`, `force_ask` | prompts unless an allow rule covers it | runs |
| nothing | allow rules decide, ask rules prompt | runs, even with an ask rule |
| `deny` | blocked | blocked |

`permissionOverrides` on an `allow` changes nothing under `request-review`.
So under `request-review` only `deny` has an effect, and under
`always-proceed` only `deny` stops anything: ask rules, `git push` included,
are not enforced there. No mode lets a hook both approve commands and leave
the rest to a prompt.

## timeout wrapper

`.bin/timeout` execs GNU `gnutimeout` when installed, else `/usr/bin/timeout`.
Ubuntu's default `timeout` is the uutils one, which re-raises a crashed
child's signal without disabling core dumps, so an aborting or segfaulting
command run under it crashes `timeout` too and triggers an Apport desktop
popup. GNU `timeout` turns off its own core dumps first. Needs `~/.bin` on
`PATH` ahead of `/usr/bin` (the `.bashrc` line above).

## Agent skills

The `afk`, `handoff-save` and `handoff-resume` skills live in their own repo,
[tjs0/agent-handoff](https://github.com/tjs0/agent-handoff), packaged as a
plugin for Claude Code, Codex and Antigravity; install it with the commands in
the setup block above. Its README covers what each skill does and how to
invoke it. Handoffs go to `~/.local/state/agent-handoffs/` and AFK logs to
`~/.local/state/agent-afk-logs/`, which the agy allow rules and
`agent-approve` (`STATE_DIRS`) open to agents.

Superpowers comes from each tool's own plugin system. Claude and Codex install
it from obra's own marketplaces, which ship releases before the official ones:
`claude plugin marketplace add obra/superpowers-marketplace` then
`superpowers@superpowers-marketplace`; `codex plugin marketplace add
obra/superpowers --ref <tag>` then `codex plugin add
superpowers@superpowers-dev` (bump the ref to update). Antigravity installs
it natively with `agy plugin install https://github.com/obra/superpowers`
(rerun to update) and bootstraps through skill discovery: the
`using-superpowers` description prompts the model to load it.

Third-party skills that ship as plain git repos are listed in
`agents/skills.txt` (name, URL, and the directory holding `SKILL.md`) and
installed for all three agents by `.bin/agent-skills-sync`; rerun it to
update. Each one is opt-in only: its description stays out of the model's
context, and it loads only when you name it (`/<name>` in Claude Code and
Antigravity, `$<name>` in Codex). The script:

- clones or fast-forwards each repo to
  `~/.local/share/agent-skills/repos/<name>`, left pristine so pulls never
  conflict;
- copies the skill directory to `~/.local/share/agent-skills/skills/<name>`,
  which also flattens repos that keep `SKILL.md` in a subdirectory (every
  agent looks only one level deep);
- patches the copy: `disable-model-invocation: true` in the `SKILL.md`
  frontmatter, honored by Claude Code and Antigravity, and
  `policy: allow_implicit_invocation: false` in `agents/openai.yaml`, honored
  by Codex;
- symlinks the copy into each agent's user skill directory:
  `~/.claude/skills/`, `~/.agents/skills/` (Codex) and
  `~/.gemini/config/skills/` (Antigravity).

It treats only symlinks into `~/.local/share/agent-skills/skills/` as its own:
it replaces those and removes one whose name has left the list, and reports
anything else in the way as an error. Claude Code's `skillOverrides` setting
could hide these skills without patching, but Codex and Antigravity ignore it,
so the patch is what covers all three. Plugin skills (superpowers,
agent-handoff) are outside this script; plugin updates would overwrite any
patch. `tests/agent-skills-sync-test.sh` covers it.

## Agent global instructions

`agents/AGENTS.md` holds the user-level instructions shared by Claude Code,
Codex, and Antigravity (`agy`). It stays agent-neutral: a rule that names one
agent's models, tools, or parameters goes in that agent's own file.

- Claude Code: `claude-config/CLAUDE.md`, symlinked to `~/.claude/CLAUDE.md`,
  imports the shared file with `@~/dotfiles/agents/AGENTS.md` and adds the
  Claude-only rules.
- Codex and Antigravity expand no `@path` includes, so `.bin/agents-md`
  generates each one's global file from the shared file followed by its own
  overlay: `codex-config/AGENTS.md` into `~/.codex/AGENTS.md`, and
  `antigravity/AGENTS.md` into `~/.gemini/config/AGENTS.md`. Rerun it after
  editing any of them. `tests/agents-md-test.sh` covers it.

## Codex and Antigravity

Claude Code is the primary agent; Codex and Antigravity get the same
instructions, skills, and Godot guard through the sections above.

Codex's `config.toml` and its execpolicy rules are tracked in
`codex-config/`, symlinked into place:

```
ln -sfn ~/dotfiles/codex-config/config.toml ~/.codex/config.toml
mkdir -p ~/.codex/rules
ln -sfn ~/dotfiles/codex-config/rules/default.rules ~/.codex/rules/default.rules
```

Codex writes through the symlinks rather than replacing them, so the trust
entries and hook hashes it records in `config.toml`, and the rules it appends
on "allow always", show up as a git diff here. `~/.codex/hooks.json` and
`~/.gemini/config/hooks.json` stay machine-local.

Both set reasoning effort per session, and the main session pays it on every
turn. In `~/.codex/config.toml`, above the first table:

```toml
model_reasoning_effort = "medium"
```

Raise it for a hard session with `codex -c model_reasoning_effort=high`. agy
takes `agy --effort <level>` per session.

agy's settings are tracked in `antigravity/settings.json`, symlinked into
place:

```
ln -sfn ~/dotfiles/antigravity/settings.json ~/.gemini/antigravity-cli/settings.json
```

agy saves settings by atomic rename ("allow always", trusting a folder,
`/config`), which replaces the symlink with a regular file.
`.bin/agy-settings-link`, a `PreInvocation` hook, moves that file over the
tracked copy and restores the link, so agy's own changes show up as a git
diff here. `tests/agy-settings-link-test.sh` covers it. In
`~/.gemini/config/hooks.json`:

```json
  "settings-link": { "PreInvocation": [ { "type": "command", "command": "~/.bin/agy-settings-link", "timeout": 10 } ] }
```

Context7 docs lookup, which Claude gets from its plugin, is a plain remote MCP
server. It works without logging in, at lower rate limits. It is registered
but disabled in all three agents: `"context7@claude-plugins-official": false`
in `~/.claude/settings.json`, `enabled = false` under
`[mcp_servers.context7]` in `~/.codex/config.toml`, and `"disabled": true` in
`~/.gemini/config/mcp_config.json`. To register it from scratch:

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

Every escalation the reviewer sees is a separate model call against the
usage limits, so the config cuts how many there are.
`[sandbox_workspace_write] writable_roots` opens Godot's and Unity's data,
config and cache directories to the sandbox. `codex-config/rules/default.rules`
allows local git writes (the sandbox keeps `.git` read-only), Godot, Xvfb and
the project test, lint and screenshot scripts outside the sandbox, bare or
under `timeout <seconds>`. Rule patterns take literal tokens or lists of
alternatives, not regex, so the timeout rule lists each duration; add one
there when an agent uses a new value. A command that starts with an
environment assignment (`FOO=1 godot ...`) matches no rule and still goes to
review. Test a rule with
`codex execpolicy check -r codex-config/rules/default.rules <command...>`.

`model_auto_compact_token_limit = 200000` compacts long sessions well before
the model's context window fills; every tool call resends the whole context,
so a session that runs to 200k+ tokens costs far more per call.

Antigravity: `antigravity/settings.json` above. Its key settings:

- `enableTerminalSandbox: false` turns off the terminal sandbox.
- `toolPermission: "request-review"`: a command runs unasked only when an
  allow rule covers it; a hook's `allow` is ignored. The `git push` ask rule
  applies.
- `agentMode` is the persisted startup mode (`default`, `accept-edits`,
  `plan`; also `/config` or `--mode`). `accept-edits` auto-approves file
  edits.
- Rules take the form `action(target)`, `command(...)` matches by prefix, and
  precedence is deny, then ask, then allow.
- `read_file(<absolute path>)` and `write_file(<absolute path>)` cover agy's
  own file tools under that directory: the handoff and `afk` skills write
  outside any workspace, `~/dotfiles` and `~/.gemini` are accessible from
  every session, and `/usr` and `~/code` are readable from every session.
- A `regex:` rule must match the whole command, arguments included, so end it
  with `( .*)?`: `command(regex:\./scripts/test\.sh)` asks for
  `./scripts/test.sh tests/foo_test.gd`.
- `command(timeout)` does not approve `timeout 60s ./scripts/test.sh`, but a
  `regex:` rule matches the whole line, `timeout` included; the script rule
  starts with an optional `(timeout [\w.]+ )?` for that.
- Each part of a chained command is checked separately, so
  `cd x && ./scripts/test.sh` asks unless `cd` is allowed too.
- At a prompt, approve once rather than "allow always" for a script: agy pins
  that rule to the exact arguments, so it never matches again. Add the
  general rule to `antigravity/settings.json` instead.

`agy -p "/config"` prints every effective setting, which catches a misspelled
key. `agy -p` cannot prompt: anything that needs approval is denied. Allow
rules apply in print mode, so `agy -p` in a trusted workspace tests a rule.


## Herdr

[Herdr](https://herdr.dev/) is the primary multiplexer. tmux stays set up as a
fallback, and the tmux sections above still apply to it. `herdr/config.toml`
is symlinked into place:

```
mkdir -p ~/.config/herdr
ln -s ~/dotfiles/herdr/config.toml ~/.config/herdr/config.toml
herdr integration install claude
~/.bin/herdr-agent-manifest
herdr plugin install tjs0/herdr-agent-usage
herdr plugin action invoke agent-usage.link
herdr plugin install tjs0/herdr-repo-worktrees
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
| `prefix o` next pane | `prefix+o` (no previous-pane binding) |
| `prefix }` swap pane | `prefix+shift+o`: `herdr-swap-next` swaps the focused pane with the next one, wrapping |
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

The [herdr-repo-worktrees](https://github.com/tjs0/herdr-repo-worktrees)
plugin keeps worktrees repo-local:

- `prefix+f` opens a popup asking for a name (`c1`, `c2`, ...), creates
  `<repo>/.worktrees/<name>` off the focused pane's commit, opens it as a
  workspace grouped under the repo in the sidebar, and starts `claude`. When
  `claude` exits, the pane stays open at a shell.
- `prefix+shift+f` confirms, then removes the focused worktree workspace's
  checkout and closes the workspace. The branch and its commits are left
  intact. Refuses if there are modified or untracked files; force with
  `herdr worktree remove --workspace <id> --force`.

Install it and set its command (the config file is machine-local):

```
herdr plugin install tjs0/herdr-repo-worktrees
printf 'command = claude\n' > "$(herdr plugin config-dir repo-worktrees)/config"
```

Herdr's built-in `new_worktree` binding is unbound in the config: it puts
checkouts under `[worktrees] directory`, a single global root, so it cannot
keep them repo-local (herdrdev/herdr#261, closed as not planned). The plugin
passes an explicit `--path` instead.

### Agent status in Herdr

The sidebar shows each agent as blocked, working, done, or idle, rolls that up
to tabs and workspaces, and keeps done visible until the pane is viewed. That
covers what `claude-tmux-balls` and the read-latch do in tmux. Herdr reads
each agent's state off the screen; the `claude` integration only adds session
restore after a server restart.

A turn that ends with background work still running stays working: Claude and
agy both resume the turn when it finishes. Herdr's manifests read a prompt with
nothing in flight as done, so `herdr/<agent>-detection-extra.toml` adds rules
for it. For Claude, they read the footer's live shell count and the agent panel
Claude lists under the footer while background agents run; both sit below the
prompt box's bottom border, out of reach of the turn summary and prompt text.
For agy, the footer's `· N subagent(s)` counter. agy's `· N task(s)` counter
stays out: a dev server left running from an earlier turn never clears it. Codex
needs no rule: a subagent it waits on keeps its working timer up, and a turn
that ends without waiting does not resume when the subagent finishes, so done
is right. A local
override replaces the whole manifest, so `herdr-agent-manifest` builds
`~/.config/herdr/agent-detection/<agent>.toml` for each extras file from the
cached remote manifest plus those rules and reloads the server. Rerun it when
`herdr server agent-manifests` shows a remote version newer than an active
override. `tests/herdr-agent-manifest-test.sh` checks the build and, against
the live server, the rules. Check a pane with `herdr agent explain <pane>`, or
a saved screen with `herdr agent explain --file <screen> --agent <agent>`.
Reporting state from hooks (`herdr pane report-agent`) would replace screen
detection outright, losing Herdr's blocked-prompt rules, so the fix stays a
screen rule.

Context and rate limits come from the
[herdr-agent-usage](https://github.com/tjs0/herdr-agent-usage) plugin
(installed in the setup block above). Each Claude and Codex row in the agent
sidebar shows its own ctx through the `$ctx` token in `rows_by_agent`, and
`tab_bar_right` shows the focused agent's account limits. The plugin's
`link` action points `~/.config/herdr/plugins/config/agent-usage/bin` at the
installed scripts, and the Claude status line, the Claude `SessionEnd` hook,
the tab bar and the Codex hooks all use that path. Its README has the wiring
for each, how fresh each agent's numbers are, and why ctx is unavailable for
agy.

Codex hooks, in `~/.codex/hooks.json` under `"hooks"` (the `SessionStart`
entry is a second group beside Herdr's own), then trust them in the TUI
(`/hooks`):

```json
    "SessionStart": [ { "hooks": [ { "type": "command", "command": "$HOME/.config/herdr/plugins/config/agent-usage/bin/codex-ctx-hook", "timeout": 10 } ] } ],
    "Stop": [ { "hooks": [ { "type": "command", "command": "$HOME/.config/herdr/plugins/config/agent-usage/bin/codex-ctx-hook", "timeout": 10 } ] } ],
    "PostToolUse": [ { "hooks": [ { "type": "command", "command": "$HOME/.config/herdr/plugins/config/agent-usage/bin/codex-ctx-hook", "timeout": 10 } ] } ]
```

Codex TUIs share one background app-server daemon, which runs every session's
hooks with the environment of the pane that started it, so without a fix all
Codex hooks report to that one pane. The `codex` function in `.sp` passes
`--no-daemon` inside Herdr, so each TUI runs its own server and hooks. Codex
fires `SessionStart` only at a session's first prompt, so the function also
reports `ctx ?%` before launching.

### Agent rate limits in Herdr

`prefix+u` runs the plugin's `agent-usage.popup` action: an "Agent Usage"
popup with a table of Claude, Codex and both agy model groups. On a Codex or
agy pane the tab bar shows that agent's limits. From a shell,
`~/.config/herdr/plugins/config/agent-usage/bin/agent-limits` prints them
(`all`, or one of `claude`, `codex`, `agy`, `agy --3p`).
