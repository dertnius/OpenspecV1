# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- Every PR so far merged with rebase: `blazor-rewrite` has no merge commits, and each change is one commit.
- `delete_branch_on_merge` is on. GitHub skips deleting a branch that is still the base of an open PR, so in a stack
  the child keeps its old base and merges into a branch nobody merges onward (#6 into `land-employee-directory`).
- `AGENTS.md` forbids force-push and rewriting history, so a stack cannot be rebased after review.
- No CI runs on the repo (`.github/workflows/` does not exist). The gates run locally, in the loop.
- The user will not run manual checks (2026-12-06), and reviews only at the PRs.

## Goals / Non-Goals

**Goals:**
- After this change merges, `/migrate-capability-to-blazor next` can run changes 4 to 8 without a stop condition that
  needs a person, other than a gate that fails twice.
- A merged stack always ends up on `blazor-rewrite`, and the loop notices when it doesn't.

**Non-Goals:**
- Merging PRs from the loop. Merging stays with the user.
- Committing a `.claude/settings.json` allowlist.
- Writing the `ui-accessibility` delta. Change 8 does that, following D5.

## Decisions

### D5: no access keys in the web app (option D)

In the web app, the Alt+letter access keys of `ui-accessibility` are not rebuilt. Keyboard users reach every control
with Tab, and the Ctrl+K command bar (D3) gets commands for the targets the keys had, for example
"Go to Employee Number" and "Add Expense". In change 8 the access-key scenarios become `wpf-only` and the command
scenarios are added as `web-only`. Gap 8 (Alt+C twice) stays a desktop gap: `wpf-only` in the web matrix.

- Why: options A, B and C depend on which Alt keys Chrome and Edge keep, and only a person can see that (headless
  Playwright has no browser menu). The user will not run that check. With D, every web scenario is provable in a
  headless e2e test, and D3 already built the command bar.
- Alternatives: A (catch Alt+letter on the page) is unprovable without the check, and Alt+F and Alt+E likely belong to
  the browser on Windows. B (HTML `accesskey`) uses a different modifier per browser. C (Alt+Shift+letter) is likely
  safe but still unverified for Edge, and it changes every key scenario anyway.
- Cost: Alt+V has no web target after D2, so it simply becomes `wpf-only`. Users who rely on access keys use Tab or
  Ctrl+K in the web app.

### Stack merge: sync, retarget, squash, verify, bottom up

`scripts/merge-stack.sh <pr>...` takes the stack's PR numbers from bottom to top. For each PR it:

1. Merges `origin/blazor-rewrite` into the PR branch with a normal merge and pushes it (no force). The branch already
   holds the parent's changes, so this merge is clean, and the PR diff shrinks to the PR's own change.
2. Retargets the PR: `gh pr edit <pr> --base blazor-rewrite`.
3. Squash-merges it: `gh pr merge <pr> --squash`. One commit per change, like the rebase merges so far.
4. Fetches and checks that `blazor-rewrite` contains the squash commit, and stops on the first failure.

- Why squash, not rebase: after a retarget, a rebase merge would replay the parent's original commits on top of their
  squashed or rebased copies, and that can fail. Squash merges only the net diff. The history looks the same as before:
  one commit per change.
- Why retarget before merging, not after: GitHub retargets only when it deletes the parent branch, and it never
  deletes a branch that an open PR uses as its base.
- Alternative: merge only the top PR and close the others. Rejected: it loses the per-change merge record and the
  per-PR review.

### Review fixes in the middle of the stack: merge upward

A fix for PR n is a new commit on branch n. The agent then merges branch n into n+1, n+1 into n+2, and so on, and
pushes each branch normally. It never rebases (no force-push).

### Pre-flight gate in the skill

Before branching, step 1 of the skill checks every merged PR whose base was not `blazor-rewrite`: it runs
`git cherry origin/blazor-rewrite <mergeCommit>`, and if any line starts with `+`, a change never landed. The loop then
stops and reports the PR. `git cherry` compares patches, not commit ids, so a stranded change that was landed with a
cherry-pick (like #6 by this change) passes.

### Run plan: all five changes headless through `scripts/run-migration.sh`

`scripts/run-migration.sh <capability>` runs one iteration and then reports its cost on the PR:

```
claude -p "/migrate-capability-to-blazor <cap>" --output-format json
       --allowedTools ... --disallowedTools ...      > loop-run-<cap>.json
        |
        v   (after claude exits)
node reads total_cost_usd, usage (input, output, cache read, cache creation tokens), num_turns, duration_ms
        |
        +--> gh pr comment on the PR of branch migrate-<cap>-to-blazor-web   ("Run cost" comment)
        +--> the same numbers into the change's row on the "Blazor-migration" wiki page
```

- Why a wrapper: the agent opens the PR from inside its own run and cannot read its token counter, and `claude -p`
  writes the exact figures only when it exits. So the cost can only be posted after the run, by the caller.
- Why all five headless: an interactive session can give its cost only through `/cost`, which the user would have to
  type and paste, and the user does not do manual steps. Each headless run also starts with a fresh context.
  Change 4 still goes first and alone; the user reviews it at the PR like the others.
- Permissions: `--allowedTools` and `--disallowedTools` (force-push, pushes to `main`) on the command line, so no
  settings file is committed. The JSON goes to `loop-run-<cap>.json` (git-ignored).
- Failure: if `claude` exits non-zero or the result has `is_error: true`, the script still posts the cost comment when
  a PR exists (a failed run costs money too), marks it as failed, and exits non-zero so a calling loop stops.
- `node` parses the JSON because `jq` and `python` are not on this machine; `node` is.
- Alternative: one interactive `/loop` for all five. Simpler, but its context builds up across iterations and the
  cost per capability can only be read from `/cost` for the whole session.

### Dialog layout for changes 4 to 7

Change 4 builds `CreateExpenseReportDialog` with the profile, the grid and Add Expense. Each later change adds one
child component file and one line in the dialog: `ExpenseTotals` (5), `ReportActions` with OK and Cancel (6),
`ChartPreview` with the disabled View Chart button (7). Change 4 creates no empty placeholders, because of the
"no spec, no code" rule. Until change 6, Esc and the overlay's close button close the dialog (D1).

## Risks / Trade-offs

- [D5 drops a keyboard path that desktop users have] -> Tab and Ctrl+K cover every target. The PR names D5 as the
  decision the user approves.
- [Syncing `blazor-rewrite` into a PR branch conflicts after review fixes] -> The script stops on the first conflict
  and reports it, and the agent resolves it on that branch with a normal commit.
- [Headless run hits a command that isn't allowlisted] -> `claude -p` fails instead of hanging. That counts as a
  failed gate; extend the list in the loop doc and rerun.
- [The wiki step needs a clone and push outside the repo] -> The agent's headless list allows `git clone` and
  `git push` only for the wiki URL. The wrapper, which runs outside the agent, adds the cost to the row afterwards.
- [The agent's run did not open a PR] -> The wrapper finds no PR for the branch, prints the cost to the console and
  writes it to the wiki row only.

## Migration Plan

Docs and a script only. Rollback is reverting the commit. The stranded `land-employee-directory` remote branch stays
until the user agrees to delete it.
