# Tasks

## 1. Wrapper: pre-run guards

- [x] 1.1 In `scripts/run-migration.sh`, call `claude -p` with `MSYS_NO_PATHCONV=1` and
  `--max-budget-usd "${MIGRATION_MAX_USD:-15}"`, and add `AskUserQuestion` to the denied tools.
  Verify: `bash -n scripts/run-migration.sh` passes. `grep -n "MSYS_NO_PATHCONV=1" scripts/run-migration.sh` shows the
  `claude` line.
- [x] 1.2 Refuse to start (exit 2) on untracked paths under `WPF/openspec/changes/` outside `archive/`, and on a change
  folder whose PR is merged but which is not archived yet. Print the paths or changes, and how to fix them.
  Verify: with a scratch untracked folder `WPF/openspec/changes/zz-test/`, the script exits 2 before `claude` runs.
  Delete the folder afterwards.

## 2. Wrapper: post-run verdict

- [x] 2.1 Add `verdict <json> <branch> <base>`. It fails the run on:
  - a blocked gate command;
  - a changed protected file (the list in design.md);
  - a `## REMOVED Requirements` section, or a dropped scenario heading in the change's delta.

  Add a **Verdict** line to the "Run cost" comment, and exit non-zero on a failed verdict.
  Verify: `scripts/run-migration.sh --report-only loop-run-expense-line-items.json expense-line-items` prints a
  failed verdict that names the blocked pre-flight. With branch `2f3d891` and base `2f3d891~1`, it also names
  `re-write/tests/ExpenseIt.Web.Tests/SpecCoverageTests.cs`.
  Done during apply:
  - #9's pre-flight was an ad-hoc `git cherry` loop from before `check-stranded-prs.sh` existed, so its verdict names
    the blocked `dotnet build`/`test` gates instead. The blocked `check-stranded-prs` call is named in the result of an
    accidental real run during apply (capability `zz-test`, $0.23, it stopped at "no spec").
  - #9's commit is flagged for `SpecCoverageTests.cs`, `docs/blazor-migration-loop.md` and the REMOVED requirement.
  - A synthetic MODIFIED delta that dropped a scenario was flagged.
  - The archive commit `70985a7` passes.
- [x] 2.2 Extend `--report-only` to take an optional `<branch> <base>`, and keep its old two-argument form working.
  Verify: the two-argument form still prints a comment, without the file checks.

## 3. Skill

- [x] 3.1 In `WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md`, add these rules:
  - stop conditions: removing a requirement or scenario, editing a protected file, any question for the user;
  - the MODIFIED rule;
  - no `python`, `py` or `jq`: use `node` or the dedicated tools;
  - dialog-scoped locators.

  Verify: `grep -n "MODIFIED\|python\|.mud-dialog" WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md` finds
  each rule.
- [x] 3.2 In step 8, before the wiki commit, read the repo's git identity and set it in the wiki clone with
  `git -C <wiki> config`, one plain command per call. Verify: the step lists the calls, and each one matches an
  allowed pattern in `scripts/run-migration.sh`.

## 4. Loop doc

- [x] 4.1 In `docs/blazor-migration-loop.md`:
  - add the new stop conditions;
  - add a Lessons table "Lessons from the session and PR review (2026-12-06)" with the eight findings and their rules;
  - in "Running it unattended": the dedicated worktree, archiving right after merge, the budget cap, and the verdict.

  Verify: the doc names `MSYS_NO_PATHCONV`, `MIGRATION_MAX_USD`, the verdict, and `git worktree`.

## 5. OpenSpec config

- [x] 5.1 Add `context`, `rules` (proposal, specs, design, tasks) and `operations.apply.guidance` to
  `WPF/openspec/config.yaml`, as in design.md. Keep the existing `schema` and `githubCopilot` keys.
  Verify: `openspec instructions specs --change harden-headless-migration-run --json` returns the new `context`, and
  `rules` that include the MODIFIED rule.

## 6. Gates and PR

- [x] 6.1 Run the gates:
  - `openspec validate harden-headless-migration-run --strict` and `openspec validate --specs --strict`;
  - the WPF build and tests;
  - the web build and tests (Release).

  Verify: all green, with test counts unchanged from `blazor-rewrite`.
- [x] 6.2 Stage explicit paths, commit, push with `git push -u origin harden-headless-migration-run`, and open the PR
  against `blazor-rewrite`. The body links the change folder and says the user approved the `config.yaml` change.
  Verify: the PR is open with base `blazor-rewrite`.

## Workflow follow-up

- After merge: archive this change, then run `scripts/run-migration.sh expense-totals` from a clean worktree.
- Later change, not this one: bring `docs/wpf-to-blazor-sequence.html` in line with the GitHub and Claude Code setup.
