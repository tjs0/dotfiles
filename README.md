```
sudo apt install tmux vim fzf ripgrep git gh
gh auth login

mkdir ~/code
cd ~/code
gh repo clone tjs0/dotfiles
cd ~

ln -s ~/code/dotfiles/.sp .sp
ln -s ~/code/dotfiles/.vimrc .vimrc
ln -s ~/code/dotfiles/.tmux.conf .tmux.conf
ln -s ~/code/dotfiles/.gitconfig .gitconfig
ln -s ~/code/dotfiles/.bin .bin
ln -s ~/code/dotfiles/.gitignore_global .gitignore_global
./code/tmux_plugin_setup.sh
./code/vim_plugin_setup.sh
```

Symlink the Claude skills (see [Claude skills](#claude-skills) for details):
```
mkdir -p ~/.claude/skills
for d in ~/code/dotfiles/claude-skills/*/; do
  ln -s "$d" ~/.claude/skills/"$(basename "$d")"
done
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
    "Stop":             [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state waiting" } ] } ],
    "Notification":     [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state waiting" } ] } ],
    "SessionEnd":       [ { "hooks": [ { "type": "command", "command": "$HOME/.bin/claude-tmux-state clear" } ] } ]
  }
```

## Claude skills

Custom [Claude Code](https://claude.ai/code) skills are tracked here under
`claude-skills/`, one directory per skill (each with a `SKILL.md`). Claude Code
discovers skills from `~/.claude/skills/`, so each one is symlinked into place
rather than copied — edit it here, and the change is live immediately.

Symlink them all with the loop in the setup block above, or one at a time:

```
ln -s ~/code/dotfiles/claude-skills/<name> ~/.claude/skills/<name>
```

Current skills:

- `lemonade-image-gen` — generate images locally via a running
  [Lemonade Server](https://lemonade-server.ai/) (OpenAI-compatible image API at
  `http://localhost:13305`, default model SD-Turbo). Ask Claude to "generate an
  image of …" and it saves a PNG to the current directory. Requires the server
  to be running (`lemonade-server serve`).

