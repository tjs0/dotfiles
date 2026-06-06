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
