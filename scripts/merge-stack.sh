#!/usr/bin/env bash
# Merge a stack of PRs into blazor-rewrite, bottom up, so no PR merges into a dead branch.
#
# GitHub retargets a child PR only when it deletes the parent's branch, and it never deletes a branch that an open PR
# uses as its base. So each PR is synced, retargeted and squash-merged here, then checked on blazor-rewrite.
# Run by a person, never by the migration loop. Never force-pushes. See docs/blazor-migration-loop.md.
#
# Usage: scripts/merge-stack.sh <pr> [<pr> ...]   (bottom of the stack first)

set -euo pipefail

TARGET=blazor-rewrite

usage() {
  echo "Usage: $0 <pr> [<pr> ...]" >&2
  echo "Merges the PRs into $TARGET in the order given (bottom of the stack first)." >&2
  exit 2
}

[ "$#" -ge 1 ] || usage
for pr in "$@"; do
  [[ "$pr" =~ ^[0-9]+$ ]] || { echo "Not a PR number: $pr" >&2; usage; }
done

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  echo "The working tree has uncommitted changes. Commit or stash them first." >&2
  exit 1
fi

start_branch=$(git rev-parse --abbrev-ref HEAD)
trap 'git checkout -q "$start_branch" 2>/dev/null || true' EXIT

for pr in "$@"; do
  state=$(gh pr view "$pr" --json state --jq .state)
  head=$(gh pr view "$pr" --json headRefName --jq .headRefName)
  if [ "$state" != "OPEN" ]; then
    echo "PR #$pr ($head) is $state, not open. Stopping." >&2
    exit 1
  fi
  echo "== PR #$pr ($head)"

  # 1. Bring the branch up to date with the target (normal merge, normal push).
  git fetch -q origin "$TARGET" "$head"
  git checkout -q -B "$head" "origin/$head"
  if ! git merge --no-edit "origin/$TARGET"; then
    git merge --abort || true
    echo "Merging $TARGET into $head conflicts. Resolve it on $head with a normal commit, then rerun." >&2
    exit 1
  fi
  git push -q origin "$head"

  # 2. Retarget, so the PR cannot merge into its old (already merged) base.
  gh pr edit "$pr" --base "$TARGET" >/dev/null

  # 3. Squash-merge. GitHub needs a moment to recompute mergeability after the retarget.
  merged=false
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
    if gh pr merge "$pr" --squash >/dev/null 2>&1; then merged=true; break; fi
    sleep 5
  done
  if [ "$merged" != true ]; then
    echo "PR #$pr could not be merged (checks, review or conflicts). Stopping." >&2
    gh pr view "$pr" --json mergeStateStatus,reviewDecision >&2 || true
    exit 1
  fi

  # 4. Verify the squash commit is on the target.
  commit=$(gh pr view "$pr" --json mergeCommit --jq .mergeCommit.oid)
  git fetch -q origin "$TARGET"
  if ! git merge-base --is-ancestor "$commit" "origin/$TARGET"; then
    echo "PR #$pr merged as $commit, but that commit is not on $TARGET. Stopping." >&2
    exit 1
  fi
  echo "   merged as ${commit:0:7}, on $TARGET"
done

echo "All ${#} PRs are on $TARGET."
