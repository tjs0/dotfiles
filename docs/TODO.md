# TODO

- Codex parity, steps that need me: trust the Godot guard (`/hooks` in the
  TUI); apply the permission settings from the README's Codex and Antigravity
  section.
- Confirm agy's sandbox mounts the workspace writable under
  `agentMode: "accept-edits"` (`echo hi > sbx.txt` runs with no prompt). If it
  stays read-only, the README's agy permissions note is wrong and prompt-free
  writes need `toolPermission: "always-proceed"`, which drops the sandbox.
- Wire `agent-approve` into `~/.gemini/config/hooks.json` (README, Agent
  command approver) and check it live: agy must send `Cwd` and honor the
  hook's `allow` for a command that bypasses the sandbox. A fresh session
  running `timeout 60s ./scripts/test.sh <one test>` should show an
  `agent-approve:` reason and no prompt. Before relying on it unattended, run
  a third adversarial review (two rounds each found real bypasses). Then
  consider a model-backed hook for what it passes on (inline code, `$`
  expansion).
- Confirm agy's prefix rules for scripts: in a fresh session,
  `timeout 60s ./scripts/test.sh <one test>` runs with no prompt. If it still
  asks, rule matching is not by word prefix and the README's agy section needs
  correcting.
- When obra/superpowers#2247 is fixed upstream, drop
  `.bin/agy-superpowers-rules`, its test, README section and the generated
  `superpowers-bootstrap` plugin, or agy gets the bootstrap twice.

- Neovim LSP and treesitter: `vim.lsp.config`/`vim.lsp.enable` per server
  (rust-analyzer first), plus treesitter highlighting.
- Retire `.vimrc`, `~/.vim/pack` and `vim_plugin_setup.sh` once Neovim has had
  a fair run. Until then, Vim in a Herdr pane can't cross out at a split edge;
  sourcing the plugin's `editor/vim.vim` would fix that if it matters.

- Propose `background_shell_working` (`herdr/claude-detection-extra.toml`)
  upstream to Herdr's Claude manifest, then drop the local override and
  `herdr-claude-manifest`.
- `tests/wt-suggest-name-test.sh` expects `claude-1` names; `wt-suggest-name`
  suggests `c1`. Update the test.
- Agent rate limits as a sidebar section instead of the `prefix+u` popup:
  Herdr has no custom sidebar section; ask upstream for one (or a
  command-backed sidebar footer).
- Decide whether to retire the tmux fallback once Herdr has had a fair run.
- tmux fallback ideas, low priority while Herdr is primary: split the yellow
  ball into blocked (`Notification`) vs. done-unread (`Stop`); an fzf picker
  over panes with `@claude_state`, blocked first; a per-session worst-state
  roll-up in `status-left`.
