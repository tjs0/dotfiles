```
sudo apt install tmux vim fzf ripgrep git gh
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

Symlink the Claude skills (see [Claude skills](#claude-skills) for details):
```
mkdir -p ~/.claude/skills
for d in ~/dotfiles/claude-skills/*/; do
  ln -s "$d" ~/.claude/skills/"$(basename "$d")"
done
```

Symlink the Claude slash commands (see [Claude commands](#claude-commands)):
```
mkdir -p ~/.claude/commands
for f in ~/dotfiles/claude-commands/*.md; do
  ln -s "$f" ~/.claude/commands/"$(basename "$f")"
done
```

Symlink the global Claude instructions (see [Claude global instructions](#claude-global-instructions)):
```
ln -s ~/dotfiles/claude-config/CLAUDE.md ~/.claude/CLAUDE.md
```

Add to end of .bashrc
```
source ~/.sp
export PATH="$HOME/.bin:$PATH"
```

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

## Claude Godot guard

`.bin/claude-godot-guard` is a `PreToolUse` hook on Bash that stops Claude from
launching Godot on the real display or with audio, so agent screenshot and
visual-check runs never pop up a window or play game music while you work. It
denies any `godot` launch that is not either `--headless` or
`xvfb-run ... godot --audio-driver Dummy ...`, and the denial tells Claude the
right form. Xvfb alone hides the window but still plays sound; `--headless`
implies the dummy audio driver. Scripts that launch Godot internally are not
inspected. Wire it up in `~/.claude/settings.json`:

```json
    "PreToolUse": [ { "matcher": "Bash", "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-godot-guard" } ] } ]
```

## timeout wrapper

`.bin/timeout` execs GNU `gnutimeout` when installed, else `/usr/bin/timeout`.
Ubuntu's default `timeout` is the uutils one, which re-raises a crashed
child's signal without disabling core dumps, so an aborting or segfaulting
command run under it crashes `timeout` too and triggers an Apport desktop
popup. GNU `timeout` turns off its own core dumps first. Needs `~/.bin` on
`PATH` ahead of `/usr/bin` (the `.bashrc` line above).

## Claude skills

Custom [Claude Code](https://claude.ai/code) skills are tracked here under
`claude-skills/`, one directory per skill (each with a `SKILL.md`). Claude Code
discovers skills from `~/.claude/skills/`, so each one is symlinked into place
rather than copied — edit it here, and the change is live immediately.

Symlink them all with the loop in the setup block above, or one at a time:

```
ln -s ~/dotfiles/claude-skills/<name> ~/.claude/skills/<name>
```

Current skills:

- `lemonade-image-gen` — generate images locally via a running
  [Lemonade Server](https://lemonade-server.ai/) (OpenAI-compatible image API at
  `http://localhost:13305`, default model SD-Turbo). Ask Claude to "generate an
  image of …" and it saves a PNG to the current directory. Requires the server
  to be running (`lemonade-server serve`).

## Claude commands

Custom Claude Code slash commands are tracked here under `claude-commands/`, one
Markdown file per command. Claude Code discovers them from `~/.claude/commands/`,
so each file is symlinked into place, like the skills. Symlinking per file rather
than the whole directory leaves room for machine-local commands alongside them.

Symlink them all with the loop in the setup block above, or one at a time:

```
ln -s ~/dotfiles/claude-commands/<name>.md ~/.claude/commands/<name>.md
```

Current commands:

- `/afk` -- work autonomously without asking for input while I'm away.
- `/handoff-save` -- reach a safe stopping point fast, commit finished work, and
  write a handoff file to `~/.claude/handoffs/` before powering off.
- `/handoff-resume` -- after a restart, find the newest handoff for the current
  directory, check it against git, and continue from its next step.

## Claude global instructions

`claude-config/CLAUDE.md` holds the user-level instructions Claude Code loads in
every project. It is symlinked to `~/.claude/CLAUDE.md` with the command in the
setup block above.


## Prior art: Herdr

[Herdr](https://herdr.dev/) is a Rust client-server terminal multiplexer built
around coding agents — "tmux rebuilt for agents". It covers much of the same
ground as the `claude-tmux-*` scripts and the worktree bindings above, so it's
worth knowing what overlaps, what this setup does better, and what's worth
stealing.

### Overlap — already covered here

| Herdr | Here |
| --- | --- |
| Agent lifecycle states (Working / Blocked / Done / Idle / Unknown) | `claude-tmux-balls` — 🟢 running, 🟡 waiting, ⚪ idle, one ball per pane |
| Done vs Idle = "has the tab been seen" | read-latch: `pane-focus-in` + `after-select-window` → `claude-tmux-read` |
| `herdr worktree create --branch X` | `prefix + f` → `wt-new` (pre-filled next-free name) |
| `herdr worktree remove --workspace X` | `prefix + g` → `wt-clean` (confirms, refuses if dirty, keeps the branch) |
| Detach/reattach with processes alive | the tmux server. Neither survives a *server* restart |

### What this setup does better

- **Rate limits and context.** `status-right` shows
  `ctx 42% │ 5h 18% (3h12m) │ 7d 61% (4d)`. Herdr is agent-agnostic and has no
  equivalent — it can't read Claude's statusLine JSON.
- **State is reported, not inferred.** Herdr detects most agents by
  pattern-matching the bottom of the terminal ("screen manifests"), with native
  integrations for a few. These balls come straight from Claude's own lifecycle
  hooks, so there's no heuristic to break when the TUI changes.
- **The background-task refinement** (see above) — Herdr would show such a
  session as Done/Blocked and pull attention for nothing.
- **No migration.** `C-Space` prefix, vi copy-mode, vim-tmux-navigator,
  tmux-jump, tmux-yank and tmux-fzf all keep working.

### What Herdr has that this doesn't

- **Multi-agent.** Codex, Cursor CLI, OpenCode, Copilot CLI, Devin, Droid, Pi,
  Kimi in one view. The hooks here are Claude-only — a Codex pane gets a bare
  window name. Worth nothing until a second agent is in daily use.
- **An agents sidebar.** State rolls up pane → tab → workspace in a sortable
  list. Balls in window names stop scaling somewhere around 8–10 windows, and
  can't answer "which ones are blocked?" without scanning.
- **Workspace as a layer above windows**, one per repo, vs. this flat window
  list plus `prefix + s` choose-tree.
- **Programmatic orchestration** — `herdr agent prompt reviewer "…" --wait`,
  `herdr agent wait X --until blocked`. One agent driving another.
- **Multi-machine in one client** (`herdr machine add workbox`).
- **Plugins + `config.toml`**, reloadable with `herdr server reload-config`.

### Ideas worth stealing

1. **Split 🟡 into blocked vs. finished.** Right now `Stop` and `Notification`
   both land on `waiting`. Herdr separates *Blocked* (needs an answer — a
   permission prompt or a question) from *Done* (turn finished, unseen). Those
   want different urgency: give them different glyphs, e.g. 🔴 blocked / 🟡
   done-unread. The hook data to tell them apart is already arriving — the two
   hooks are distinct call sites in `claude-tmux-state`.
2. **An agents picker.** A `prefix` binding that fzf's over all panes with
   `@claude_state` set, sorted blocked-first, and jumps to the chosen one.
   tmux-fzf is already installed and `@claude_state` is already a pane option,
   so this is mostly a `tmux list-panes -a -F` one-liner.
3. **A workspace layer.** Herdr's one-workspace-per-repo maps onto tmux sessions
   rather than windows. `prefix + s` already sorts sessions by name; a
   session-level state roll-up (worst state of any pane in the session) in
   `status-left` would make a many-repo day legible.
4. **Agent-to-agent orchestration.** `send-keys` plus polling `@claude_state`
   gets most of `herdr agent prompt --wait`. Fiddly, but the state machine that
   makes it possible already exists.
5. **`pane_history`-style scrollback persistence** across server restarts —
   Herdr ships it as experimental and flags that it writes sensitive content to
   disk. Same caveat would apply here.
