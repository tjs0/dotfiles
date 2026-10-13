## Antigravity

### Delegation

- Work inline by default. The built-in subagents (`self`, `research`) run
  on your own model and start cold, re-reading the README, plan, and source
  files, so a subagent per plan task costs more than doing the tasks
  inline.
- Worker models: `invoke_subagent` takes no model, so delegating never buys
  a cheaper tier. Spawn a subagent only for: a large self-contained chunk
  that returns a short report; a broad read-only search (`research`);
  screenshot inspection.
- Screenshot model: your own. The worker still keeps the image out of the
  main session's context.
