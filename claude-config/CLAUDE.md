@~/dotfiles/agents/AGENTS.md

## Claude Code

- Subagent model: pass `model` on every Agent call.
  - `haiku`: read-only search and lookup (Explore, claude-code-guide,
    "where is X"), running a test or build and reporting failures,
    summarizing logs, diffs or transcripts, screenshot inspection, and
    mechanical edits whose exact code the plan gives.
  - `sonnet`: a plan task that needs light judgment (steps given but not
    the code, wiring across several files), and any task Haiku got wrong
    once.
  - `opus`: delegated design or planning, code review, and a task the plan
    leaves to judgment (no code given, "profile then decide", an invariant
    a wrong call would silently break). When you pick Opus for an
    execution task, say why in one line as you dispatch it.
- Prefer a fresh agent with an explicit model over `fork`: forks run on
  the main model. Fork only when the task needs this conversation.
