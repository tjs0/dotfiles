## Codex

- Worker models: GPT-6.1 Sol with medium effort for ordinary
  implementation; GPT-6 Luna with low effort for narrow searches and
  straightforward preflight checks; GPT-6.1 Sol with high effort for
  difficult debugging or consequential reviews. Use an available supported
  model if the preferred one is unavailable.
- Spawn workers with `fork_turns="none"`.
- When idle with workers outstanding, call `wait_agent` with `timeout_ms`
  600000-900000; it returns as soon as a worker finishes, so a long timeout
  costs no latency.
