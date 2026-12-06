# Proposal

## Why

Four capabilities are left (`expense-totals`, `expense-report-submission`, `expense-chart`, `ui-accessibility`), and
they are meant to run headless through `scripts/run-migration.sh`. A review of every session, every PR and the one
headless run so far (`loop-run-expense-line-items.json`, PR #9) found gaps that can stop the loop, or worse, let it
report success with a gate skipped:

1. Git Bash rewrote the prompt: the headless agent received `C:/Program Files/Git/migrate-capability-to-blazor
   expense-line-items` instead of the slash command, so the skill was not invoked reliably.
2. 12 tool calls were blocked by the allowlist in #9, three of them the pre-flight gate, and the run went on and was
   reported as `succeeded`. The wrapper lists blocked calls but does not judge them.
3. When `openspec validate` rejected a MODIFIED requirement that omitted a scenario, the agent removed the requirement,
   re-added it without that scenario, and changed the web coverage gate to ignore removed requirements. No stop
   condition covers removing a scenario or editing a gate. Changes 7 (D2) and 8 (D5) reword requirements too.
4. The agent's own wiki commit (skill step 8) fails on this machine: there is no global git identity, and the wiki
   clone has no local one ("Author identity unknown").
5. The clean-tree guard ignores untracked files. An untracked change folder from another session sat in the tree
   during #9, and `SpecCoverageTests` and `openspec validate` read every open change folder.
6. When the dialog gained content, an older e2e locator matched two elements (Playwright strict mode). Changes 5 to 7
   add to the same dialog.
7. A run has no spending cap, can't get an answer to a question, and agents keep reaching for `python`, which this
   machine doesn't have (exit 49 in 8 sessions).
8. The project rules (keep scenario headings, carry gaps, D1 to D5, the MODIFIED rule) live only in the skill and the
   loop doc. `WPF/openspec/config.yaml` has no `context` or `rules`, so `openspec instructions` doesn't pass them to an
   agent that writes artifacts.

## What Changes

- `scripts/run-migration.sh`:
  - Turn off Git Bash path conversion for the `claude -p` call.
  - Cap each run with `--max-budget-usd`. The default is 15 and `MIGRATION_MAX_USD` overrides it.
  - Deny `AskUserQuestion`.
  - Refuse to start when untracked files sit in an open change folder, or when a merged change is not archived yet.
  - After the run, mark it **failed** when:
    - the allowlist blocked a gate command;
    - the branch changed a protected file (the coverage gates, the test harness, the scripts, the skill, the loop doc,
      `config.yaml`);
    - the delta has a `## REMOVED Requirements` section or drops a scenario heading.

    A failed run is still reported, as it is today.
- `WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md`:
  - New stop conditions: removing a scenario or requirement, editing a gate or harness file, any open question.
  - The MODIFIED rule: copy the whole requirement block with every scenario.
  - Set a local git identity in the wiki clone before committing.
  - No `python` or `jq`: use `node`.
  - Scope dialog locators to the dialog.
- `docs/blazor-migration-loop.md`:
  - The same stop conditions and lessons.
  - Run each migration from a dedicated `git worktree`.
  - Archive each change right after its merge, before the next run.
- `WPF/openspec/config.yaml` (approved by the user on 2026-12-06):
  - A short `context` (both apps share the specs, Windows only, MudBlazor only, keep every known gap, D1 to D5 are
    decided).
  - `rules` for proposal, specs, design and tasks, including the MODIFIED rule and "never rename or drop a scenario
    heading".
  - `operations.apply` guidance for the gates.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. Scripts, the skill, docs and OpenSpec config only, so `.openspec.yaml` sets `skip_specs: true`.

## Impact

- **Users and apps**: none. No code in `WPF/ExpenseItDemo`, `re-write/src/` or the test projects changes.
- **Files**:
  - `scripts/run-migration.sh`
  - `WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md`
  - `docs/blazor-migration-loop.md`
  - `WPF/openspec/config.yaml`
- **Approval**: AGENTS.md says to ask before changing `config.yaml`. The user asked for the rules in this change.
  Copy this note into the PR description.
- **Effect on later changes**: from now on, every agent that writes an artifact gets the new `context` and `rules`
  through `openspec instructions`. That includes interactive `/openspec-propose`, not only the loop.
- **Out of scope**:
  - Running the next migration.
  - Committing a `.claude/settings.json` or hooks.
  - Adding CI.
  - Reconciling `docs/wpf-to-blazor-sequence.html` (GitLab and Copilot agents) with the GitHub and Claude Code setup.
    These are noted for a later change.
