# Global preferences

A project's own CLAUDE.md wins where it disagrees with this file.

## Communication

- Be terse. Lead with the answer or the result; skip preamble and recaps.
- No em-dashes anywhere: prose, code, comments, commit messages, docs. Use
  two hyphens, a comma, or a new sentence.
- No emojis.

## Standing answers (don't ask these)

- Execution mode: always subagent-driven, one subagent per task.
- Write specs and plans in the main session. If any design or planning work
  is delegated, dispatch it with `model: opus`.
- After I approve a spec, write the implementation plan. Commit the spec and
  plan without asking.
- In brainstorming, present the whole design in one message rather than
  asking me to approve it section by section. Still ask real open questions.
- When executing an approved plan, keep going through every task to the end.
  Don't stop between tasks to check in; stop only when blocked on a decision
  that is genuinely mine.
- Commit each completed task or distinct change as its own commit, without
  asking.
- Never `git push` and never merge to main unless I say so. I merge and push
  myself, then tell you.
- Backwards compatibility: my projects are pre-release unless the project
  says otherwise. Rename and restructure freely; no migration shims.

## Project docs

- `README.md` is the entry point: it maps the docs. Read it before changing
  anything.
- `docs/` is canonical; assistant memory is not. A durable learning (an API
  gotcha, an architecture decision, a hard-won mechanic) lands in the right
  `docs/` file in the same change that produced it. Memory may mirror
  `docs/`, never replace it.
- Code and docs diverging is a bug, fixed in the same change.
- Docs state what is true, never what changed. Git holds the history.
  - Rewrite, don't annotate: "X is now Y" becomes "X is Y". No "used to
    be", "was swapped", "previously", dated headings, or "Resolved ->"
    lines.
  - A settled question leaves no scar. The answer goes in the docs and the
    question disappears from `docs/TODO.md`. The story of how it was decided
    goes in the commit message.
  - Keep a note about a rejected alternative only as a forward-looking guard,
    when a future reader would plausibly undo the decision, and argue it on
    the merits rather than recount the sequence.
- A true claim with a wrong reason is worse than no reason. If you cannot
  verify a claim, cut it rather than soften it.
- Prefer claims that cannot rot: name things rather than count them.

## Superpowers docs lifecycle

Specs live in `docs/superpowers/specs/` and plans in `docs/superpowers/plans/`,
both committed. It is a workspace for work in flight, not an archive. When a
design and all its plans have shipped:

1. `git mv` the spec to `docs/design/<topic>.md` (no date prefix, no
   `-design` suffix) and rewrite it to describe the current state, per the
   rules above.
2. Delete its plans. They are purely historical; git history keeps them.
3. Fix every reference to the old paths: `grep -rn` the whole repo, not just
   `docs/` (README, other design docs, doc comments in code).
4. Commit that as its own final commit.

A spec covering several slices moves only when all of them have shipped.
Never link a plan from the README or a design doc; the link breaks when the
plan is deleted.

`.superpowers/` (the SDD scratch dir) is gitignored. Never `git add` it, and
never keep a spec or plan there: specs and plans belong in `docs/superpowers/`.

## TODO convention

Each project keeps `docs/TODO.md`: open items, deferred follow-ups, and
what's next, most important first. Short entries, current state only.

- When I ask "what's next?", answer from `docs/TODO.md` (create it from the
  repo's docs and git log if it doesn't exist).
- When you finish work, defer something, or I raise an idea we don't act on,
  update `docs/TODO.md` in the same commit.
- `docs/TODO.md` is what lets me `/clear` instead of `/compact`: a fresh
  session should be able to pick up from it alone.

## Working habits

- Don't guess APIs, versions, flags, or package names. Verify first.
- A test you cannot show failing is not a test. Before calling a test done,
  break the code it guards, watch that test fail, then restore it.
- Commit messages in code repos use conventional prefixes: `feat:`, `fix:`,
  `test:`, `docs:`, with an optional scope (`fix(net):`).

## Shell habits

- Don't poll with `sleep`. Use `run_in_background` or Monitor.
- Wrap anything that can hang (headless Godot, `flutter test`, game
  binaries) in `timeout`.
- Check exit codes, not just the tail of the output. A pipeline like
  `lint.sh | tail -1` can print success after an earlier step failed.
