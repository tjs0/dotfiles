@~/dotfiles/agents/AGENTS.md

## Claude Code

- Subagent model: pass `model` on every Agent call.
  - `haiku`: read-only search and lookup (Explore, claude-code-guide,
    "where is X"), running a test or build and reporting failures,
    summarizing logs, diffs or transcripts, screenshot inspection, and
    mechanical edits whose exact code the plan gives.
  - `sonnet`: executing a plan task, including writing bodies the plan
    leaves out when it pins files, signatures and tests, and wiring
    across several files. Also any task Haiku got wrong once.
  - `opus`: delegated design or planning, code review, and a plan task
    that leaves a design decision open (an interface the plan doesn't
    pin, "profile then decide", an invariant a wrong call would silently
    break), or that Sonnet got wrong once. When you pick Opus for an
    execution task, say why in one line as you dispatch it.
- Prefer a fresh agent with an explicit model over `fork`: forks run on
  the main model. Fork only when the task needs this conversation.
