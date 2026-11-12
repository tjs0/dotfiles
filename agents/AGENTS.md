# Global preferences

A project's own AGENTS.md or CLAUDE.md wins where it disagrees with this file.

## Communication

- Be terse. Lead with the answer or the result; skip preamble and recaps.
- No em-dashes anywhere (prose, code, comments, commits, docs). Use two
  hyphens, a comma, or a new sentence.
- No emojis.
- American spelling everywhere, identifiers and data keys included ("color",
  "gray", "canceled"). Leave vendored code, URLs, external titles, and
  third-party API names as they are.

## Standing answers (don't ask these)

- Execution mode: selective delegation. Use one agent for small changes.
  Delegate substantial independent tasks when it reduces total work.
- Write specs and plans in the main session.
- After I approve a spec, write the plan. Commit spec and plan unasked.
- In brainstorming, present the whole design in one message. Still ask real
  open questions.
- Execute an approved plan to the end without checking in between tasks;
  stop only when blocked on a decision that is genuinely mine.
- Commit each completed task or distinct change as its own commit, unasked.
  Never push or merge to main unless I say so.
- My projects are pre-release unless they say otherwise: rename and
  restructure freely, no migration shims.

## Efficient agent execution

- These preferences override skill defaults, including these superpowers
  rules. Keep required verification and use focused checks appropriate to
  the change.
  - Brainstorming: present the whole design in one message, not one
    question per message or an approval after each section.
  - Execution: selective delegation, even when a plan's header names
    subagent-driven-development as a required sub-skill.
  - Review: review a completed feature once, as below, not a task review
    after every task.
  - Worker models: the model choices in your agent's own section, not the
    cheapest tier that fits.
  - Waiting on workers: the waiting rule below, not short waits with a
    status line between them.
  - Skill use: invoke a skill when it covers the task. A question or a
    trivial edit that no skill covers needs no skill check.
- Review a completed substantial feature once. Add intermediate independent
  reviews for consequential risks or uncertain interfaces, rather than
  automatically reviewing every implementation task.
- Set each worker's model and reasoning effort explicitly when supported,
  from the model choices in your agent's own section. Escalate when the
  cheaper configuration cannot do the task well.
- Spawn workers without your conversation history when supported. Supply
  a concise brief with the objective, relevant paths, constraints,
  acceptance criteria, and required verification. Pass additional context
  only when needed.
- Reuse a suitable existing worker for related follow-ups. Avoid spawning
  another agent solely to repeat work already completed.
- While workers run, perform useful independent work; don't wait while
  you have any. When idle with workers outstanding, wait in long blocking
  stretches, never short polls. After a timeout, wait again without
  status-only model work or repeated status queries.
- Don't poll long shell commands with repeated sleeps. Run a long test
  suite in the foreground under `timeout`, or hand it to a worker and wait
  on that worker.
- Send worker messages for new information, decisions, or blockers. Avoid
  routine progress requests and repeated reminders. Keep user updates brief
  and at the frequency required by the environment.

## Screenshots

- Never view an image in the main session: every image stays in context
  for all later turns. Verify with text first (test output, logs, state
  dumps).
- When a visual check is needed, capture the screenshots to files and spawn
  one worker, on the screenshot model your agent's own section names, with
  the paths and the exact questions to answer. It returns a text verdict.
  Batch several checks into one worker.
- The worker downscales before viewing unless fine detail matters:
  `ffmpeg -loglevel error -y -i in.png -vf scale=640:-1 small.png`.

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
- A spec or plan commit updates `docs/TODO.md` in the same commit, so it
  names the planned work and where it stands, with the path of the spec or
  plan to resume from. Work in flight or planned next goes first.

## Working habits

- Don't guess APIs, versions, flags, or package names. Verify first.
- A test you cannot show failing is not a test: break the code it guards,
  watch it fail, restore.
- Commit messages use conventional prefixes (`feat:`, `fix:`, `test:`,
  `docs:`) with an optional scope (`fix(net):`).
- No AI attribution in commits or PRs: no `Co-authored-by` trailers, no
  "Generated with" lines.
- Keep git history linear: no merge commits, ever. Integrate a branch,
  including a parallel worktree's, by rebasing it onto its target and
  fast-forwarding (`git merge --ff-only`), or by cherry-picking.
- Put worktrees inside the repo they belong to, under `.worktrees/`
  (`git worktree add .worktrees/<name> -b <branch>`), with `.worktrees/` in
  the repo's `.gitignore`. Remove each worktree and its branch once merged.
- Wrap anything that can hang (headless Godot, `flutter test`, game
  binaries) in `timeout`. Every background command gets one, wait loops
  included (`timeout 20m bash -c 'until ...; done'`): a hung background task
  never notifies you.
- Don't write a loop that waits for another background task; its completion
  notification already wakes you. Never poll with `pgrep -f "<string>"`
  from a loop: it matches the loop's own command line, so the loop never
  ends.

## Test gating

The whole suite is expensive; run it where it catches something the narrower
run cannot. Per-task commits make a late failure cheap to trace with
`git bisect run`.

- Per task or commit: the tests the change wrote or touched, plus the
  project's changed-file selection when it has one. Not the whole suite.
- End of a plan, before the final review, and before reporting a feature
  done: the project's default tier, once.
- Slow tier (`--full` or the project's equivalent): before a release, and
  when the change touches what the project's docs say needs it.
- CI is not the gate. Don't push to trigger it; the local runs above are.
- Check exit codes, not just the tail of the output: `lint.sh | tail -1`
  can print success after an earlier step failed.
