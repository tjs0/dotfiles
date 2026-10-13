## Codex

### Delegation

- Work inline by default. A Codex worker starts cold and re-reads the
  README, plan, and source files on its own budget, so a worker per plan
  task usually costs more than doing the tasks inline.
- Spawn a worker only for: a large self-contained chunk that returns a short
  report; a narrow search or preflight check; a long test or build run;
  screenshot inspection.
- Worker models: GPT-6 Luna with low effort for searches, preflight checks,
  running a test or build and reporting failures, summarizing logs or
  diffs, mechanical edits whose exact code the plan gives, and screenshot
  inspection; GPT-6.1 Sol with medium effort for other implementation;
  GPT-6.1 Sol with high effort only for a final review of a substantial
  feature or debugging that stalled at medium. Use an available
  supported model if the preferred one is unavailable.
- Spawn workers with `fork_turns="none"`.
- When idle with workers outstanding, call `wait_agent` with `timeout_ms`
  600000-900000; it returns as soon as a worker finishes, so a long timeout
  costs no latency.

### Screenshots

- Screenshot model: Luna. Escalate to Sol only if Luna's verdict is
  unclear.

### Reading

- Locate with `rg -n`, then read only the needed range with `sed -n`.
  Don't `cat` whole source files, specs, or plans; read only the plan task
  in hand.
- Keep `max_output_tokens` small (2000-4000) unless the full output is
  needed.
