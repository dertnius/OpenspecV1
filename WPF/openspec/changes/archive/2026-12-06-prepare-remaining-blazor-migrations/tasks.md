# Tasks

## 1. Land decisions D1 to D4

- [x] 1.1 On branch `prepare-remaining-blazor-migrations` (from `origin/blazor-rewrite`), cherry-pick `cdac955` and
  `6ba55ed`. Verify: `grep -c "D1" docs/blazor-migration-loop.md` is non-zero and
  `git cherry HEAD bcb9012` prints no `+` line for those two commits.

## 2. Record D5 in the loop doc

- [x] 2.1 In `docs/blazor-migration-loop.md`, add D5 (option D) to "Decisions for the remaining changes", replace
  "Open: the access-key scheme" with a short note on why D was chosen, drop tasks 1.1 and 1.2 for change 8, and update
  the row of change 8 in the order table. Verify: the doc no longer says "manual key check" or "Until D5 is recorded".

## 3. Stack merge procedure

- [x] 3.1 Write `scripts/merge-stack.sh` (bash, `gh`, `git`): for each PR number bottom up, merge
  `origin/blazor-rewrite` into its branch and push, retarget to `blazor-rewrite`, squash-merge, fetch and verify the
  squash commit is on `origin/blazor-rewrite`; stop on the first failure. Never force-push. Verify:
  `bash -n scripts/merge-stack.sh` passes and running it with no arguments prints its usage and exits non-zero.
- [x] 3.2 Add a "Merging the stack" section to the loop doc: the script, the rule that the agent never merges, and
  "review fixes are merged upward, never rebased". Verify: the section names the script and the upward-merge rule.

## 4. Skill fixes

- [x] 4.1 Add the pre-flight gate to step 1 of `WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md`: for each
  merged PR whose base was not `blazor-rewrite`, `git cherry origin/blazor-rewrite <mergeCommit>` must print no `+`
  line, else stop and report. Add it to the doc's stop conditions. Verify: after task 1.1, the check passes for #6 run
  by hand against the branch.
- [x] 4.2 Remove the `EditBoxControlLibrary` restore from step 7 of the skill and from the doc's "Lessons" row;
  replace it with "restore any tracked `Properties/*.Designer.cs` the build modified". Verify:
  `grep -rn EditBoxControlLibrary docs/blazor-migration-loop.md WPF/.claude/skills` finds nothing.

## 5. Run plan and dialog layout

- [x] 5.1 Write `scripts/run-migration.sh <capability>`: run `claude -p "/migrate-capability-to-blazor <cap>"
  --output-format json` with the `--allowedTools` and `--disallowedTools` lists into `loop-run-<cap>.json`; then parse
  it with `node` and post a "Run cost" comment (USD, input, output, cache read and cache creation tokens, turns,
  duration, success or failure) on the PR of `migrate-<cap>-to-blazor-web` with `gh pr comment`, and add the numbers to
  the wiki row; exit non-zero on a failed run. Add a `--report-only <json>` mode that skips `claude` and prints the
  comment text. Verify: `bash -n` passes, `--report-only` on a sample JSON prints the expected comment, and every
  command the skill runs (openspec, dotnet, git checkout/add/commit/push, gh pr create/list/view) is in the allow list.
- [x] 5.2 In "Running it unattended" and "Cost tracking" of the loop doc, document the run plan (all five changes
  headless, one at a time, through the wrapper, change 4 first) and that the cost lands as a PR comment and in the
  wiki row. Update step 9 of the skill's report so it no longer promises a cost figure. Verify: the doc names the
  script and no longer tells the user to type `/cost` for migration runs.
- [x] 5.3 In the order table, pin the dialog layout: change 4 builds `CreateExpenseReportDialog` without placeholders;
  5, 6 and 7 add `ExpenseTotals`, `ReportActions` and `ChartPreview`, one file and one line each. Verify: rows 4 to 7
  name their component.

## 6. Housekeeping

- [x] 6.1 Add `re-write/.vscode/` and `loop-run*.json` to the root `.gitignore`. Verify: `git status --short` no longer
  lists `re-write/.vscode/`.
- [x] 6.2 Add `.gitattributes` with `*.sh text eol=lf`: with `core.autocrlf=true` a Windows checkout gave the scripts
  CRLF line endings, which bash cannot run (found during apply). Verify: after a fresh checkout, `file scripts/*.sh`
  reports no CRLF and `bash scripts/merge-stack.sh` prints its usage.

## 7. Gates and PR

- [x] 7.1 Run the gates: `openspec validate prepare-remaining-blazor-migrations --strict`,
  `openspec validate --specs --strict`, the WPF build and tests, the web build and tests (Release). Verify: all green,
  counts unchanged from `blazor-rewrite`.
- [x] 7.2 Stage explicit paths, commit, push with `git push -u origin prepare-remaining-blazor-migrations`, and open the
  PR against `blazor-rewrite`. The body links the change folder and says that approving it approves D5. Verify: PR
  open with base `blazor-rewrite`.

## Workflow follow-up

- After merge, archive the change and start change 4 with `scripts/run-migration.sh expense-line-items`.
- Ask the user whether to delete the stale remote branch `land-employee-directory`.
