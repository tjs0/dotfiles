# TODO

- Codex parity, a step that needs me: apply the Codex permission settings
  from the README's Codex and Antigravity section.
- Codex `/clear` keeps the old `$ctx` on the Herdr sidebar until the next
  prompt: no Codex hook fires on `/clear` itself.
- Decide `agent-approve`'s future: no agy mode honors its approvals while
  still prompting for the rest (README, Agent command approver, decision
  table). Options: drop it; keep only its parsing for a deny-only hook; or
  turn its rules into regex allow rules where they fit.
- A cheap agy worker tier: a custom Markdown agent with `model: flash` for
  lookups, test runs and screenshots, then name it in
  `antigravity/AGENTS.md`. Built-in subagents inherit the parent model.
- A model-backed agy hook for commands `agent-approve` passes on (inline
  code, `$` expansion), so they need not fall through to a prompt.
- Replace the commit-commands plugin with an own commit skill in
  `agent-skills/` (conventional prefixes, no attribution, linear history,
  one step at a time) if anthropics/claude-plugins-official#1545 stays
  unfixed: `/commit-push-pr` allowlists a nonexistent `git checkout
  --branch` and both commands batch dependent git steps into one message.

- Neovim LSP and treesitter: `vim.lsp.config`/`vim.lsp.enable` per server
  (rust-analyzer first), plus treesitter highlighting.
- Retire `.vimrc`, `~/.vim/pack` and `vim_plugin_setup.sh` once Neovim has had
  a fair run. Until then, Vim in a Herdr pane can't cross out at a split edge;
  sourcing the plugin's `editor/vim.vim` would fix that if it matters.

- agy context usage on the Herdr agent sidebar (`$ctx`, as Claude and Codex
  rows have): needs a readable source; agy's conversation SQLite stores
  protobuf blobs (`gen_metadata`, `steps`).

- Herdr upstream: background agents counted as working (herdrdev/herdr#5004
  for Claude, #2354 for agy; distinct-state idea in discussion #5264). Once
  their manifests cover it, drop
  `herdr/*-detection-extra.toml` and `herdr-agent-manifest`.
- Codex in Herdr with a background subagent: check whether a turn that ends
  with one running reads done (`herdr agent explain`), and add
  `herdr/codex-detection-extra.toml` if so. Untested: the probe hit Codex's
  usage limit.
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
