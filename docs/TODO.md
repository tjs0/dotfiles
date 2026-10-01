# TODO

- Codex/Antigravity parity, steps that need me: trust the Godot guard in
  Codex (`/hooks` in the TUI); apply the permission settings from the README's
  Codex and Antigravity section; optionally `codex mcp login context7` (the
  first browser attempt failed with a `redirect_uri` mismatch).
- Antigravity's Superpowers bootstrap hook never runs: the plugin ships a
  Claude-format `hooks.json` and agy logs "command hook must specify
  'command'". Skills still load. Try `agy plugin install
  https://github.com/obra/superpowers` again, else report upstream.
- Confirm what `toolPermission: "proceed-in-sandbox"` does in agy (sandbox
  scope, network) before relying on it.

- Neovim LSP and treesitter: `vim.lsp.config`/`vim.lsp.enable` per server
  (rust-analyzer first), plus treesitter highlighting.
- Retire `.vimrc`, `~/.vim/pack` and `vim_plugin_setup.sh` once Neovim has had
  a fair run. Until then, Vim in a Herdr pane can't cross out at a split edge;
  sourcing the plugin's `editor/vim.vim` would fix that if it matters.

- Herdr shows a Claude turn that ends with background tasks still running as
  done. If that pulls attention for nothing in practice, report state from
  Claude's hooks with `herdr pane report-agent --source custom:...`, which
  takes over from screen detection. Open questions: whether reporting as agent
  `claude` conflicts with the `herdr:claude` integration, and filtering the
  `Notification` hook to permission prompts so idle nags don't read as blocked.
- `tests/wt-suggest-name-test.sh` expects `claude-1` names; `wt-suggest-name`
  suggests `c1`. Update the test.
- Decide whether to retire the tmux fallback once Herdr has had a fair run.
- tmux fallback ideas, low priority while Herdr is primary: split the yellow
  ball into blocked (`Notification`) vs. done-unread (`Stop`); an fzf picker
  over panes with `@claude_state`, blocked first; a per-session worst-state
  roll-up in `status-left`.
