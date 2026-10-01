@~/dotfiles/agents/AGENTS.md

## Claude Code

- Subagent model: `model: sonnet` by default, including implementing a plan
  task whose code or steps the plan spells out. Use `model: opus` for
  delegated design or planning, code review, and a task the plan leaves to
  judgment (no code given, "profile then decide", an invariant a wrong call
  would silently break). When you pick Opus for an execution task, say why
  in one line as you dispatch it.
