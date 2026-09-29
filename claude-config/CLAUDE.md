# Global preferences

A project's own CLAUDE.md wins where it disagrees with this file.

## Communication

- Be terse. Lead with the answer or the result; skip preamble and recaps.
- No em-dashes anywhere (prose, code, comments, commits, docs). Use two
  hyphens, a comma, or a new sentence.
- No emojis.
- American spelling everywhere, identifiers and data keys included ("color",
  "gray", "canceled"). Leave vendored code, URLs, external titles, and
  third-party API names as they are.

## Standing answers (don't ask these)

- Execution mode: subagent-driven.
- Write specs and plans in the main session.
- Subagent model: `model: sonnet` by default, including implementing a plan
  task whose code or steps the plan spells out. Use `model: opus` for
  delegated design or planning, code review, and a task the plan leaves to
  judgment (no code given, "profile then decide", an invariant a wrong call
  would silently break). When you pick Opus for an execution task, say why
  in one line as you dispatch it.
- After I approve a spec, write the plan. Commit spec and plan unasked.
- In brainstorming, present the whole design in one message. Still ask real
  open questions.
- Execute an approved plan to the end without checking in between tasks;
  stop only when blocked on a decision that is genuinely mine.
- Commit each completed task or distinct change as its own commit, unasked.
  Never push or merge to main unless I say so.
- My projects are pre-release unless they say otherwise: rename and
  restructure freely, no migration shims.

## Project docs

- `README.md` maps the docs. Read it before changing anything.
- `docs/` is canonical; assistant memory may mirror it, never replace it. A
  durable learning (API gotcha, architecture decision, hard-won mechanic)
  lands in the right `docs/` file in the same change.
- Code and docs diverging is a bug, fixed in the same change.
- Docs state what is true, never what changed: no "now", "used to be",
  "previously", dated headings, or "Resolved ->" lines. A settled question
  leaves `docs/TODO.md`; the story goes in the commit message.
- Keep a rejected alternative only as a forward-looking guard, argued on the
  merits, when a future reader would plausibly undo the decision.
- A true claim with a wrong reason is worse than no reason. If you cannot
  verify a claim, cut it rather than soften it.
- Prefer claims that cannot rot: name things rather than count them.

## Superpowers docs lifecycle

Specs go in `docs/superpowers/specs/`, plans in `docs/superpowers/plans/`,
both committed; it is a workspace for work in flight. When a design and all
its plans have shipped, in one final commit: `git mv` the spec to
`docs/design/<topic>.md` (no date prefix, no `-design` suffix) and rewrite it
as current state, delete its plans, and fix every reference repo-wide.
Never link a plan from the README or a design doc.

`.superpowers/` is gitignored scratch: never `git add` it or keep specs or
plans there.

## TODO convention

Each project keeps `docs/TODO.md`: open items, deferred follow-ups, and
what's next, most important first. Short entries, current state only; a
fresh session must be able to resume from it alone.

- "What's next?" is answered from `docs/TODO.md` (create it from the docs
  and git log if missing).
- When you finish work, defer something, or I raise an idea we don't act on,
  update `docs/TODO.md` in the same commit.

## Working habits

- Don't guess APIs, versions, flags, or package names. Verify first.
- A test you cannot show failing is not a test: break the code it guards,
  watch it fail, restore.
- Commit messages use conventional prefixes (`feat:`, `fix:`, `test:`,
  `docs:`) with an optional scope (`fix(net):`).
- Keep git history linear: no merge commits, ever. Integrate a branch,
  including a parallel worktree's, by rebasing it onto its target and
  fast-forwarding (`git merge --ff-only`), or by cherry-picking.
- Wrap anything that can hang (headless Godot, `flutter test`, game
  binaries) in `timeout`.
- Check exit codes, not just the tail of the output: `lint.sh | tail -1`
  can print success after an earlier step failed.
