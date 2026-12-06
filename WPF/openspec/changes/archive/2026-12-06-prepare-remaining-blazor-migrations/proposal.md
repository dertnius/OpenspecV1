# Proposal

## Why

Five capabilities are left to migrate (`expense-line-items`, `expense-totals`, `expense-report-submission`,
`expense-chart`, `ui-accessibility`), and the user wants the loop to run them without stopping. Today it cannot:

- Decisions D1 to D4 never reached `blazor-rewrite`. PR #6 merged into `land-employee-directory` after that branch had
  already merged, so its two commits (`cdac955`, `6ba55ed`) exist only on the deleted `record-migration-decisions`
  branch. A loop that branches from `blazor-rewrite` would not see them.
- The same stranding will repeat on the four-deep stack. `delete_branch_on_merge` is on, but GitHub does not delete a
  branch that is the base of another open PR, so the child PR is never retargeted and merges into a dead branch.
- `ui-accessibility` stops at task 1.1, a manual Alt-key check in Chrome and Edge. The user will not do manual checks
  (2026-12-06), so the access-key scheme has to be chosen without one.
- The skill still restores `WPF/EditBoxControlLibrary/...`, which was removed; a headless run has no allowlist; and
  `re-write/.vscode/` keeps showing up as untracked.

## What Changes

- Land D1 to D4 on `blazor-rewrite` by cherry-picking `cdac955` and `6ba55ed`.
- Record **D5: no access keys in the web app (option D)**. Tab order plus Ctrl+K commands (D3) replace the Alt+letter
  keys. It is the only option every scenario of which a headless test can prove, so it needs no manual key check.
  Task 1.1 and 1.2 of the open access-key section are removed; change 8 starts with its delta.
- Add a stack merge procedure to `docs/blazor-migration-loop.md` and a script `scripts/merge-stack.sh` that retargets
  each PR to `blazor-rewrite` before merging it, bottom up, and verifies it landed. Review fixes in the middle of the
  stack are merged upward, never rebased (no force-push).
- Add a pre-flight gate to the skill: stop if a merged PR's merge commit is not on `origin/blazor-rewrite`.
- Fix the skill's step 7 (drop `EditBoxControlLibrary`), and the matching "Lessons" row.
- Add `scripts/run-migration.sh <capability>`: runs one migration headless with `claude -p` and an `--allowedTools`
  list on the command line (no settings file is committed), then posts the run's exact cost, tokens, turns and
  duration as a comment on the change's PR and adds them to the wiki row. All five remaining changes run through it,
  so every migration PR carries its cost next to its evidence.
- Pin the dialog layout for change 4 (one child component per later change) in the order table.
- Ignore `re-write/.vscode/` and `loop-run*.json` in `.gitignore`.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. Process docs, a helper script and `.gitignore` only, so `.openspec.yaml` sets `skip_specs: true`. D5 is recorded
here; the `ui-accessibility` spec delta that applies it belongs to `migrate-ui-accessibility-to-blazor-web`.

## Impact

- **Users and apps**: none. No code in `WPF/` or `re-write/src/` changes.
- **Docs**: `docs/blazor-migration-loop.md`, `WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md`.
- **Scripts**: new `scripts/merge-stack.sh` (bash and `gh`). The agent never runs it on its own; merging stays with the
  user. New `scripts/run-migration.sh` (bash, `claude`, `node`, `gh`).
- **Approval**: D5 is a behavior decision for the web app. Approving this proposal approves D5. Copy this note into the
  PR description.
- **Out of scope**: the five migrations themselves, any `.claude/settings.json`, and deleting the stale remote branch
  `land-employee-directory` (deleting is "Ask first").
