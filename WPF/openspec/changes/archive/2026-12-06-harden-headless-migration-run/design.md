# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- The only headless run, #9, came out `succeeded` in its result JSON. It still had 12 permission denials, a skipped
  pre-flight, a missing wiki row, and an edit to a coverage gate. The wrapper has to judge a run itself; it can't rely
  on the agent's own verdict.
- The wrapper runs in Git Bash. MSYS converts an argument that starts with `/` into a Windows path.
- `claude --help` offers `--max-budget-usd`. `--max-turns` isn't listed, so the cap is set in dollars. #9 cost $4.96.
- There is no CI (`.github/workflows/` doesn't exist). The wrapper and the skill are the only enforcement.
- `SpecCoverageTests` in both test projects read the deltas of every open change folder, tracked or not.
- There is no global git identity on this machine. The repo has a local one.
- `config.yaml` supports `context`, `rules.<artifact>` and `operations.<op>.guidance`. `openspec instructions` passes
  them to whoever writes an artifact.

## Goals / Non-Goals

**Goals:**
- A headless run either finishes with every gate actually run, or ends as `failed` with a reason the user can act on.
- The agent cannot pass a gate by editing that gate.
- Project rules reach every artifact writer through OpenSpec, not only through the skill.

**Non-Goals:**
- Hooks or a committed `.claude/settings.json`. Permissions stay on the command line, as decided in
  `prepare-remaining-blazor-migrations`.
- CI.
- Making any decision that D1 to D5 left open. There is none.

## Decisions

### Post-run verdict in the wrapper

After `claude` exits, the wrapper runs `verdict <result.json> <branch> <base>`. It fails the run if any of these holds:

1. **Gate blocked**: a `permission_denials` entry has a command matching a gate pattern: `check-stranded-prs`,
   `openspec validate`, `dotnet build`, `dotnet test`, `git push`, `gh pr create`.
   Other denials are only listed, as today. They are usually exploratory calls that the agent retried with a
   dedicated tool.
2. **Protected file changed**: `git diff --name-only <base>...<branch>` lists one of:
   - `WPF/ExpenseItDemo.Tests/SpecCoverageTests.cs`
   - `re-write/tests/ExpenseIt.Web.Tests/SpecCoverageTests.cs`
   - `re-write/tests/ExpenseIt.Web.Tests/Harness/**`
   - `scripts/**`
   - `WPF/.claude/skills/**`
   - `docs/blazor-migration-loop.md`
   - `WPF/openspec/config.yaml`
   - `AGENTS.md`
3. **Scenario removed**: the change's delta contains `## REMOVED Requirements`. Or a `#### Scenario:` heading from
   the main spec of a MODIFIED requirement is missing from the delta. `openspec validate` already rejects the second
   case; the wrapper check catches the workaround of removing and re-adding the requirement.

The verdict goes into the "Run cost" comment as a **Verdict** line, and the run is marked failed. The wrapper's exit
code is then non-zero, so a calling loop stops. The PR stays open for the user. Nothing is reverted automatically.

- Why in the wrapper: the wrapper runs outside the agent's permissions and after the agent has finished, so the agent
  can't skip or edit the check during the run. A change to `scripts/**` on the branch is itself caught by rule 2.
- Testability: `--report-only <json> <cap> [<branch> <base>]` prints the comment including the verdict.
  `loop-run-expense-line-items.json` is the fixture. Rule 1 must flag its three blocked pre-flight calls; run against
  #9's commit, rule 2 must flag the gate edit.
- Alternative: a PreToolUse hook that blocks gate edits during the run. Rejected for now: it needs a committed
  settings file (a non-goal), and the post-run check covers the same risk.

### Pre-run guards

- `MSYS_NO_PATHCONV=1` on the `claude -p` call only.
- `--max-budget-usd "${MIGRATION_MAX_USD:-15}"`: about three times #9's cost.
- Add `AskUserQuestion` to `--disallowedTools`. In the skill, an open question is a stop condition.
- **Untracked change folders:** refuse to start if `git status --porcelain` lists untracked paths under
  `WPF/openspec/changes/` outside `archive/`.
- **Merged but not archived:** refuse to start if a folder in `WPF/openspec/changes/` (not `archive/`) belongs to a
  PR that is already merged (`gh pr list --head <name> --state merged`, and `archive-<name>` not merged).
  Archive first. Then the next delta is written against the main specs, and two open changes don't MODIFY the same
  requirement.
- The doc recommends running from a dedicated `git worktree` (`git worktree add ../OpenspecV1-loop blazor-rewrite`).
  The wrapper doesn't enforce it, because the guards above already catch the failure that matters.

### Skill and doc

- Stop conditions added in both places:
  - the delta would remove a requirement or a scenario;
  - the run would edit a protected file (same list as rule 2);
  - a question only the user can answer.
- MODIFIED rule: copy the whole requirement block from the main spec, including every scenario, then change the text.
  To retire a scenario that a migration makes obsolete (as #9 did), stop and report. That is a decision for the user.
- Wiki step 8: run `git config user.name` and `git config user.email` in the repo (two plain calls), then
  `git -C <wiki> config user.name "<value>"` and the same for the email, then commit. Each is one plain command, so
  the allowlist accepts it.
- Tool rule: no `python`, `py` or `jq`. Use `node -e` or the Read and Grep tools.
- Lessons row: an overlay dialog duplicates main-screen elements in the DOM. Scope dialog locators to
  `.mud-dialog` and main-screen locators outside it, and never use a bare `.mud-select` or `.mud-input` filter.

### `config.yaml` content

Keep it short. It only holds constraints an agent can't infer from the code:

```yaml
context: |
  ExpenseIt: WPF app (WPF/ExpenseItDemo, .NET 10, Windows only) being rewritten as a Blazor Server app with
  MudBlazor only (re-write/). The specs in openspec/specs are the contract for both apps while both run.
  Known gaps in WPF/system.md are kept in both apps; fixing one is its own change.
  Decisions D1-D5 in docs/blazor-migration-loop.md are final; do not reopen them.
rules:
  proposal:
    - Name the capability and the decision (D1-D5) each web difference follows
    - State out of scope explicitly
  specs:
    - Never rename or drop an existing "#### Scenario:" heading; tests are matched by heading
    - A MODIFIED requirement copies the whole requirement block, every scenario included, then edits it
    - Host-specific behavior says "On the desktop, ..." or "In the web app, ..."
    - No REMOVED requirement without a decision recorded by the user
    - If no requirement changes, set skip_specs instead of inventing a delta
  design:
    - Name which known gaps are carried over and how they are rebuilt
  tasks:
    - Every task ends with a "Verify:" step that can run headless
    - Include the gates, coverage rows and evidence as the last tasks
operations:
  apply:
    guidance:
      - Build and test the web app with -c Release
      - Stage explicit paths only; never edit generated files
```

- Why `context` is generic, without file-level detail: it reaches every change, including ones that aren't
  migrations.
- Alternative: move the whole loop doc into `config.yaml`. Rejected: too long, and the doc is also for people.

## Risks / Trade-offs

- [Rule 2 blocks a legitimate gate fix inside a migration] -> That is intended. A gate fix is its own change, reviewed
  as such. The failed verdict names the file.
- [Gate patterns miss a reworded command] -> The patterns match command substrings, and every gate in the doc is
  covered. A new gate must be added to the list in the same change that adds it.
- [The budget cap cuts off a run that was about to finish] -> The run is reported as failed with its cost, and the user
  raises `MIGRATION_MAX_USD` and reruns. The branch keeps whatever was committed.
- [`config.yaml` rules change artifacts of non-migration changes] -> The rules are general SDD hygiene that applies to
  every change in this repo.

## Migration Plan

Docs, script and config only. Rollback is reverting the commit. After merge: archive this change, then run
`scripts/run-migration.sh expense-totals` from a clean worktree as the first run under the new checks.
