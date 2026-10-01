# TODO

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
