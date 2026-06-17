#!/usr/bin/env python3
"""Clean up git worktrees and merged branches.

By default removes worktrees whose branch is merged into the base
branch and whose working tree is clean, then deletes those branches,
then deletes any orphan merged branches (no worktree), then prunes
the worktree registry.

Usage:
    cleanup.py [--dry-run] [--force] [--base BRANCH]

The script intentionally refuses to delete an unmerged branch even
with --force. If you need that, do it manually.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from dataclasses import dataclass


@dataclass
class Worktree:
    path: str
    branch: str | None
    locked: bool
    detached: bool
    bare: bool


def run(cmd: list[str], cwd: str | None = None, check: bool = True) -> str:
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, check=False)
    if check and r.returncode != 0:
        sys.stderr.write(f"command failed: {' '.join(cmd)}\n{r.stderr}")
        sys.exit(r.returncode)
    return r.stdout


def list_worktrees() -> list[Worktree]:
    """Parse `git worktree list --porcelain`."""
    out = run(["git", "worktree", "list", "--porcelain"])
    worktrees: list[Worktree] = []
    cur: dict = {}

    def flush() -> None:
        if not cur:
            return
        branch = cur.get("branch")
        if branch and branch.startswith("refs/heads/"):
            branch = branch[len("refs/heads/") :]
        worktrees.append(
            Worktree(
                path=cur["path"],
                branch=branch,
                locked=cur.get("locked", False),
                detached=cur.get("detached", False),
                bare=cur.get("bare", False),
            )
        )

    for line in out.splitlines():
        if not line:
            flush()
            cur = {}
            continue
        if line.startswith("worktree "):
            flush()
            cur = {"path": line[len("worktree "):]}
        elif line.startswith("HEAD "):
            cur["head"] = line[len("HEAD "):]
        elif line.startswith("branch "):
            cur["branch"] = line[len("branch "):]
        elif line == "detached":
            cur["detached"] = True
        elif line == "bare":
            cur["bare"] = True
        elif line == "locked" or line.startswith("locked"):
            cur["locked"] = True
    flush()
    return worktrees


def is_dirty(path: str) -> bool:
    r = subprocess.run(
        ["git", "-C", path, "status", "--porcelain"],
        capture_output=True, text=True, check=False,
    )
    if r.returncode != 0:
        return True
    return bool(r.stdout.strip())


def merged_branches(base: str) -> set[str]:
    out = run(["git", "branch", "--merged", base, "--format=%(refname:short)"])
    return {b.strip() for b in out.splitlines() if b.strip()}


def all_local_branches() -> set[str]:
    out = run(["git", "branch", "--format=%(refname:short)"])
    return {b.strip() for b in out.splitlines() if b.strip()}


def current_branch() -> str | None:
    out = run(["git", "rev-parse", "--abbrev-ref", "HEAD"]).strip()
    return out if out != "HEAD" else None


def base_branch_exists(base: str) -> bool:
    r = subprocess.run(
        ["git", "show-ref", "--verify", "--quiet", f"refs/heads/{base}"],
        check=False,
    )
    return r.returncode == 0


def classify(worktrees: list[Worktree], base: str, force: bool) -> dict:
    merged = merged_branches(base)
    plan = {
        "keep_main": [],
        "remove": [],
        "skip_unmerged": [],
        "skip_dirty": [],
        "skip_detached": [],
    }
    # The first worktree returned is the primary one (per git docs).
    main_path = worktrees[0].path if worktrees else None
    for wt in worktrees:
        if wt.path == main_path or (wt.branch == base):
            plan["keep_main"].append(wt)
            continue
        if wt.detached or wt.branch is None:
            plan["skip_detached"].append(wt)
            continue
        if wt.branch not in merged:
            plan["skip_unmerged"].append(wt)
            continue
        if is_dirty(wt.path) and not force:
            plan["skip_dirty"].append(wt)
            continue
        plan["remove"].append(wt)
    return plan


def orphan_merged_branches(worktrees: list[Worktree], base: str) -> list[str]:
    """Branches that are merged but have no worktree (and aren't base)."""
    wt_branches = {wt.branch for wt in worktrees if wt.branch}
    cur = current_branch()
    merged = merged_branches(base)
    orphans = []
    for b in sorted(merged):
        if b == base:
            continue
        if b == cur:
            continue
        if b in wt_branches:
            continue
        orphans.append(b)
    return orphans


def print_plan(plan: dict, orphans: list[str], base: str) -> None:
    print(f"Cleanup plan (base = {base})")
    print()

    if plan["keep_main"]:
        print("KEEP (primary worktree / base branch):")
        for wt in plan["keep_main"]:
            print(f"  {wt.path}  [{wt.branch}]")
        print()

    if plan["remove"]:
        print("REMOVE (worktree + branch):")
        for wt in plan["remove"]:
            lock = " (locked)" if wt.locked else ""
            print(f"  {wt.path}  [{wt.branch}]{lock}")
        print()

    if plan["skip_unmerged"]:
        print("SKIP (branch has unmerged commits):")
        for wt in plan["skip_unmerged"]:
            print(f"  {wt.path}  [{wt.branch}]")
        print()

    if plan["skip_dirty"]:
        print("SKIP (worktree has uncommitted changes):")
        for wt in plan["skip_dirty"]:
            print(f"  {wt.path}  [{wt.branch}]")
        print()

    if plan["skip_detached"]:
        print("SKIP (detached HEAD / no branch):")
        for wt in plan["skip_detached"]:
            print(f"  {wt.path}")
        print()

    if orphans:
        print("ORPHAN BRANCH (merged, no worktree, will be deleted):")
        for b in orphans:
            print(f"  {b}")
        print()

    if not (plan["remove"] or orphans):
        print("Nothing to clean up.")


def execute(plan: dict, orphans: list[str], force: bool) -> dict:
    summary = {"removed_worktrees": [], "deleted_branches": [], "failures": []}

    # 1. Remove worktrees + their branches.
    for wt in plan["remove"]:
        try:
            if wt.locked:
                run(["git", "worktree", "unlock", wt.path], check=False)
            wt_args = ["git", "worktree", "remove", wt.path]
            if force:
                wt_args.append("--force")
            run(wt_args)
            summary["removed_worktrees"].append(wt.path)
            # -d only deletes if merged; we already classified as merged
            # but use -d (not -D) anyway as a belt-and-braces check.
            run(["git", "branch", "-d", wt.branch])
            summary["deleted_branches"].append(wt.branch)
        except SystemExit:
            summary["failures"].append((wt.path, wt.branch))

    # 2. Delete orphan merged branches.
    for b in orphans:
        try:
            run(["git", "branch", "-d", b])
            summary["deleted_branches"].append(b)
        except SystemExit:
            summary["failures"].append((None, b))

    # 3. Prune worktree registry.
    run(["git", "worktree", "prune"])

    return summary


def print_summary(summary: dict) -> None:
    print()
    print("Done.")
    if summary["removed_worktrees"]:
        print(f"  Removed {len(summary['removed_worktrees'])} worktree(s):")
        for p in summary["removed_worktrees"]:
            print(f"    {p}")
    if summary["deleted_branches"]:
        print(f"  Deleted {len(summary['deleted_branches'])} branch(es):")
        for b in summary["deleted_branches"]:
            print(f"    {b}")
    if summary["failures"]:
        print(f"  Failures: {len(summary['failures'])}")
        for path, branch in summary["failures"]:
            print(f"    {path} / {branch}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument(
        "--force", action="store_true",
        help="also clean up dirty worktrees (branch deletion still requires merged)",
    )
    parser.add_argument("--base", default="main", help="base branch (default: main)")
    args = parser.parse_args()

    # Verify we're in a git repo
    r = subprocess.run(
        ["git", "rev-parse", "--git-dir"],
        capture_output=True, text=True, check=False,
    )
    if r.returncode != 0:
        sys.stderr.write("Not in a git repository.\n")
        return 1

    if not base_branch_exists(args.base):
        sys.stderr.write(f"Base branch '{args.base}' not found locally.\n")
        return 1

    worktrees = list_worktrees()
    plan = classify(worktrees, args.base, args.force)
    orphans = orphan_merged_branches(worktrees, args.base)

    print_plan(plan, orphans, args.base)

    if args.dry_run:
        print()
        print("(dry run — nothing changed)")
        return 0

    if not (plan["remove"] or orphans):
        return 0

    summary = execute(plan, orphans, args.force)
    print_summary(summary)
    return 0 if not summary["failures"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
