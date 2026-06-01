# Shared helpers for the wt-* worktree scripts. Sourced, not executed.

# Print absolute path to the MAIN working tree of the repo containing $1,
# even when $1 is itself a linked worktree. Returns non-zero if not a repo.
wt_main_root() {
  local src="$1" common
  common="$(git -C "$src" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
  dirname "$common"
}

# Validate a worktree/branch name. Allowed: [A-Za-z0-9._-], not empty,
# not starting with '-' or '.'. Prints reason to stderr and returns 1 on failure.
wt_validate_name() {
  local name="$1"
  if [ -z "$name" ]; then
    echo "error: worktree name must not be empty" >&2
    return 1
  fi
  case "$name" in
    -*|.*)
      echo "error: worktree name must not start with '-' or '.': $name" >&2
      return 1 ;;
  esac
  if ! printf '%s' "$name" | grep -qE '^[A-Za-z0-9._-]+$'; then
    echo "error: name may only contain letters, digits, '.', '_', '-': $name" >&2
    return 1
  fi
  return 0
}

# Print the default branch for the repo at $1 (e.g. 'main'); falls back to 'main'.
wt_default_branch() {
  local src="$1" ref
  if ref="$(git -C "$src" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)"; then
    echo "${ref#origin/}"
  else
    echo "main"
  fi
}
