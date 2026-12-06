#!/usr/bin/env bash
# Pre-flight for the migration loop: did every merged PR reach blazor-rewrite?
#
# A PR in a stack merges into its parent's branch. If that branch had already merged, the PR's commits never reach
# blazor-rewrite (PR #3 and #6 did this). For each merged PR whose base was not blazor-rewrite, this fetches the PR's
# head (refs/pull/<n>/head, kept by GitHub even after the branch is deleted) and runs git cherry against
# blazor-rewrite. git cherry compares patches, so a change landed later with a cherry-pick passes.
#
# Exit codes: 0 every merged PR landed, 1 a PR is stranded (listed on stderr), 2 the check could not run.
# Usage: scripts/check-stranded-prs.sh   (from anywhere in the repository)
# STRANDED_CHECK_REF=<commit> checks against that commit instead of origin/blazor-rewrite, without fetching (for tests).

set -uo pipefail

TARGET=blazor-rewrite

fail() { echo "Pre-flight could not run: $*" >&2; exit 2; }

git rev-parse --git-dir >/dev/null 2>&1 || fail "not inside the repository"
REF=${STRANDED_CHECK_REF:-}
if [ -z "$REF" ]; then
  git fetch -q origin "$TARGET" || fail "git fetch origin $TARGET failed"
  REF="origin/$TARGET"
fi

prs=$(gh pr list --state merged --limit 500 --json number,baseRefName \
  --jq ".[] | select(.baseRefName != \"$TARGET\") | .number") || fail "gh pr list failed"

stranded=0
checked=0
for pr in $prs; do
  git fetch -q origin "refs/pull/$pr/head" || fail "could not fetch the head of PR #$pr"
  head=$(git rev-parse FETCH_HEAD) || fail "no head for PR #$pr"
  missing=$(git cherry "$REF" "$head") || fail "git cherry failed for PR #$pr"
  missing=$(printf '%s\n' "$missing" | grep '^+' || true)
  checked=$((checked + 1))
  if [ -n "$missing" ]; then
    stranded=$((stranded + 1))
    echo "PR #$pr is stranded: these commits are not on $TARGET:" >&2
    printf '%s\n' "$missing" | while read -r _ sha; do git log -1 --format="  %h %s" "$sha" >&2; done
  fi
done

if [ "$stranded" -gt 0 ]; then
  echo "$stranded stranded PR(s). Land them on $TARGET with a cherry-pick PR before migrating." >&2
  exit 1
fi
echo "Pre-flight passed: $checked merged PR(s) with another base, all on $TARGET."
