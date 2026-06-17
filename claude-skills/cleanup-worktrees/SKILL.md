---
name: cleanup-worktrees
description: Use when the user wants to clean up git worktrees and the local branches they sit on, especially after a multi-agent worktree session. Triggers on phrases like "clean up worktrees", "remove old worktrees", "prune merged branches", "delete agent worktrees", "tidy up branches", or any cleanup-after-rebase situation. Removes worktrees whose branch is merged into a base branch (usually `main`), then deletes those branches, then prunes the worktree registry. Safe by default — never touches worktrees with unmerged work or dirty changes unless forced.
---

# Cleanup Worktrees

## What this does

Removes git worktrees and their associated branches once their work has
been merged into a base branch (default `main`). Multi-agent sessions
often leave behind `.claude/worktrees/agent-*` directories on `task/*`
branches; after those branches are merged, the worktrees and branches
become clutter. This skill clears them safely.

It also deletes any "orphan" branches that are merged but have no
worktree.

## When to skip

- The user wants to wipe a specific worktree by hand — just run the
  git commands directly, no skill needed.
- The user wants to delete unmerged work. This skill refuses by
  design. Tell them and exit; let them use `git branch -D` explicitly.

## Workflow

Run in three steps. Don't fuse them — the dry-run-then-confirm-then-execute
shape is the safety mechanism.

### Step 1: Dry run

From the repo root:

```bash
python3 ~/.claude/skills/cleanup-worktrees/scripts/cleanup.py --dry-run
```

This prints a plan with four buckets:
- `REMOVE` — worktrees whose branch is merged into base and whose tree
  is clean. Will be removed + the branch deleted.
- `KEEP` — the main worktree itself (never touched).
- `SKIP (unmerged)` — branch has commits not in base. Untouched.
- `SKIP (dirty)` — worktree has uncommitted changes. Untouched.
- `ORPHAN BRANCH` — merged branch with no worktree. Will be deleted.

### Step 2: Show the plan and confirm

Show the dry-run output to the user verbatim. Then ask whether to
proceed. Specifically call out anything in `SKIP (unmerged)` or
`SKIP (dirty)` — those are the cases where you might be about to leave
work behind that the user thinks they're cleaning up.

If the user has unmerged branches they meant to merge first, stop and
let them handle that before continuing.

### Step 3: Execute

Same command, without `--dry-run`:

```bash
python3 ~/.claude/skills/cleanup-worktrees/scripts/cleanup.py
```

The script runs, reports what was removed, and prunes the worktree
registry at the end. Report the summary back to the user.

## Flags

- `--dry-run` — plan only, no changes.
- `--base BRANCH` — base branch to compare merges against (default
  `main`). Use this on repos where the trunk is `master`, `develop`,
  etc.
- `--force` — *also* clean up dirty worktrees. The branch deletion
  still respects merged-status — dirty + unmerged is still skipped.
  Avoid unless the user is explicit. Dirty work in a worktree usually
  represents in-progress effort.

## What the script does, mechanically

For each non-main worktree:
1. Check if the branch is reachable from `<base>` (i.e., merged).
2. Check if the worktree has uncommitted changes.
3. If merged and clean: `git worktree unlock` (if locked),
   `git worktree remove`, `git branch -d <branch>`.
4. If unmerged or dirty: report it, skip.

Then: any branch that's merged into base but has no worktree gets
deleted too.

Finally: `git worktree prune`.

The script never force-deletes a branch (`-D`). If you genuinely need
to drop an unmerged branch, do it by hand — the skill won't.

## Why this design

- **Refuses unmerged deletion** because losing in-progress work is much
  worse than leaving a directory around for another day.
- **Default base is `main`** because that's the overwhelming convention;
  the flag exists for the exceptions.
- **Dry-run by default in workflow** because cleanup is one of those
  operations where "oops" is cheap to prevent and expensive to recover
  from.
- **Worktree removed before branch deletion** because git refuses to
  delete a branch that's checked out in a worktree.
