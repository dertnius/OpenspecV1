# Blazor migration loop: one capability per iteration

How to migrate one WPF capability to the Blazor web app in `re-write/`, end to end, and how to let an agent run the
loop unattended until every capability is migrated. It refines stations 4 and 5 of
`docs/wpf-to-blazor-sequence.html` with the test gates, evidence, and PR flow that the first three changes
(`add-blazor-web-shell`, `migrate-employee-profile-to-blazor-web`, `migrate-employee-directory-to-blazor-web`) proved.
Tools, time and cost of that first run: `docs/blazor-migration-run-report.md`.

## Goal

> Every capability in `WPF/openspec/specs/` has rows in `re-write/scenario-coverage.md`, every one of its scenarios is
> automated in `re-write/` or justified as `manual` / `wpf-only`, and each migration is a reviewed PR with evidence.

The loop stops when the goal is met, or when a gate fails twice in a row on the same step (see "Stop conditions").

## The iteration

```
 pick next capability ---> branch ---> change artifacts ---> validate --strict
        ^                                                          |
        |                                                          v
   wiki + PR <--- evidence <--- all tests green <--- implement + tests
```

| # | Step | Command or artifact | Gate (must hold before the next step) |
|---|---|---|---|
| 1 | Pick the next capability | Order below. Skip capabilities that already have rows in `re-write/scenario-coverage.md` | One capability picked |
| 2 | Branch | `git checkout -b migrate-<cap>-to-blazor-web <previous change branch>` (stacked) | Branch name = change name |
| 3 | Read | `openspec show <cap> --type spec`, the WPF view and model files, the capability's tests in `WPF/ExpenseItDemo.Tests` | |
| 4 | Scaffold | `openspec new change migrate-<cap>-to-blazor-web` | `.openspec.yaml` exists |
| 5 | Artifacts | `proposal.md`, `specs/<cap>/spec.md` (delta), `design.md`, `tasks.md` (see "Writing the delta") | `openspec validate <change> --strict` passes |
| 6 | Implement | Razor + MudBlazor in `re-write/src/ExpenseIt.Web`. Tick each task `- [x]` as it lands | `dotnet build re-write/ExpenseIt.Web.slnx -warnaserror` |
| 7 | Tests | One `[Fact(DisplayName = "<cap> / <Scenario>")]` per web scenario, `[Trait("Layer","unit"|"e2e")]`. Add the capability's rows to `re-write/scenario-coverage.md`, and `web-only` rows for new web scenarios to `WPF/ExpenseItDemo.Tests/scenario-coverage.md` | Both coverage gates pass |
| 8 | Full check | See "Gates" | All five commands green |
| 9 | Evidence | `EVIDENCE_DIR=re-write/evidence/<change> dotnet test re-write/ExpenseIt.Web.slnx` | One PNG per e2e test, plus `scenario-coverage-report.md` |
| 10 | Commit, push, PR | One commit per change. PR base = previous change branch (or `blazor-rewrite` for the first) | PR open, links change folder and evidence |
| 11 | Wiki | Update the "Blazor migration" wiki page: row per change with status, PR link, counts | Wiki pushed |

Archive (`/openspec-archive-change <change>`) only after the PR is merged, oldest change first.

### Writing the delta

The specs are the contract for both apps while both run. So:

- Keep every existing scenario heading. The WPF tests are matched by heading, and renaming one breaks the WPF gate.
- Reword WPF-only requirement text to be host-neutral, or say "On the desktop, ..." and "In the web app, ...".
- Add a web scenario only where the web behavior differs (for example "No Exit in the web app"). Mark it `web-only` in
  the WPF matrix.
- A scenario that only holds on the desktop, or needs a screen that is not migrated yet, is `wpf-only` in the web
  matrix, with the reason. The change that migrates the missing screen flips it to automated.
- No visible behavior change beyond what the web forces. Known gaps (see `WPF/system.md`) are carried over as they are.
  Fixing a gap is its own change, for both apps.
- If no requirement changes at all, set `skip_specs: true` in `.openspec.yaml` instead of inventing a delta.

### Gates

Run from the repo root, with `dotnet` = `"/c/Program Files/dotnet/dotnet.exe"` in Git Bash:

```bash
(cd WPF && openspec validate <change> --strict && openspec validate --specs --strict)
dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror
dotnet test WPF/ExpenseItDemo.Tests
dotnet build re-write/ExpenseIt.Web.slnx -c Release -warnaserror
EVIDENCE_DIR=re-write/evidence/<change> dotnet test re-write/ExpenseIt.Web.slnx -c Release --no-build
```

Release keeps the gates independent of a locally running Debug app (see "Lessons").

### Stop conditions

Stop the loop and report instead of guessing when:

- A gate fails twice on the same step after a fix attempt.
- The capability needs a decision that only a person can make: a new NuGet package, removing a capability
  (for example `edit-box-control`), fixing a known gap, or a behavior change the web doesn't force.
- A delta would have to rename an existing scenario.

## Capability order

Done by the first three changes: `application-shell`, `employee-profile`, `input-validation` (all its scenarios; the
dialog change still has to apply the number rule to the Cost column, which the "Rule usage" requirement names but no
scenario tests), `employee-directory`.

Remaining, in dependency order:

| Order | Change | Capabilities | Notes |
|---|---|---|---|
| 4 | `migrate-expense-line-items-to-blazor-web` | `expense-line-items`, the dialog's read-only profile | Creates the Create Expense Report dialog and sets `MigrationStatus.CreateExpenseReportDialog` to true. Flips "Windows share one report", "Open the dialog from the button" and "Profile values carried into the dialog" to automated. Cost uses `NumberRule` without a length. Web shortcut: the user asked for Ctrl+N, but Chrome and Edge reserve it (new window) and pages can't intercept it; Ctrl+Shift+C opens DevTools. Proposed instead: a command bar like VS Code's, opened with Ctrl+K, with Create Expense Report as a command. Confirm with the user before writing the delta |
| 5 | `migrate-expense-totals-to-blazor-web` | `expense-totals` | Keep the stale-total gap |
| 6 | `migrate-expense-report-submission-to-blazor-web` | `expense-report-submission` | OK and Cancel. Cancel doesn't roll back (gap) |
| 7 | `migrate-expense-chart-to-blazor-web` | `expense-chart` | Bars as plain HTML/CSS. MudBlazor charts only if they can show the same labels |
| 8 | `migrate-ui-accessibility-to-blazor-web` | `ui-accessibility` | Browser access keys collide with Alt+F and others. Needs a decision before the delta |
| - | `remove-edit-box-control` ([#4](https://github.com/dertnius/OpenspecV1/pull/4)) | `edit-box-control` | Decided 2026-12-06: removed, not migrated. The library was unused. Nothing left to migrate |

## Lessons from the first three changes

Each of these cost a retry in the first run. An unattended loop must handle them up front.

| Trap | Rule |
|---|---|
| `git add -A` swept in editor files (`re-write/.vscode/`) and `WPF/EditBoxControlLibrary/Properties/Resources.Designer.cs`, which the WPF build regenerates | Stage explicit paths only. Before committing, run `git checkout -- WPF/EditBoxControlLibrary/Properties/Resources.Designer.cs` if it shows as modified |
| A developer running the app (`dotnet run`) locks `bin/Debug` and the build fails | Build and test the web app with `-c Release`. The e2e fixture starts the build of the same configuration |
| A relative `EVIDENCE_DIR` resolved against the test host's folder | The harness resolves it against the repo root. Pass `re-write/evidence/<change>` |
| bUnit failed to dispose MudBlazor services (async only) | Hold a `BunitContext` in the test class and dispose it in `IAsyncLifetime.DisposeAsync` |
| `MudTooltip` has no `role="tooltip"`, and several tooltips exist per page | Locate `.mud-tooltip.mud-popover-open` |
| `MudMenu` doesn't close on Escape | Close it with a click outside the menu |
| A `MudMenuItem` whose `OnClick` awaits a dialog keeps its menu open behind the dialog | Start the dialog without awaiting it |
| MudBlazor writes every bound value, even an invalid one | Buffer the text in the component and commit to the model only when the rule passes |
| An invalid field: MudBlazor marks several elements with `mud-input-error` | Assert `aria-invalid="true"` on the input and an empty `.mud-input-helper-text` |
| Blazor Server: a test can read a value before the server processed it | Prove the round trip first: an invalid value turns the field red, the valid value clears it |
| Full-page screenshots resize the page and hide hover tooltips | Viewport screenshots with animations disabled (done in `Evidence`) |
| A capability whose requirements already hold in a browser | No delta: set `skip_specs: true` and say why in the proposal. Prove it with e2e tests |

## Running it unattended

### One iteration with the skill

`WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md` holds the iteration as numbered steps. In Claude Code,
from `WPF/`:

```text
/migrate-capability-to-blazor expense-line-items
```

### The loop

Let the agent pace itself until the goal holds:

```text
/loop /migrate-capability-to-blazor next
```

Each turn runs one iteration (`next` picks the first capability in the order above without web rows) and ends with
the PR link. The loop ends when no capability is left, or on a stop condition.

Headless, for CI or a scheduled run, with cost and token usage in the JSON result:

```bash
cd WPF
claude -p "/migrate-capability-to-blazor next" --output-format json > ../loop-run.json
# loop-run.json has total_cost_usd, usage (input/output/cache tokens), num_turns and duration_ms
```

Permissions the loop needs without prompts (add them to `.claude/settings.json` only after review):
`Bash(openspec *)`, `Bash("/c/Program Files/dotnet/dotnet.exe" *)`, `Bash(git checkout *)`, `Bash(git add *)`,
`Bash(git commit *)`, `Bash(git push -u origin migrate-*)`, `Bash(gh pr create *)`, and the file tools in `re-write/`
and `WPF/openspec/changes/`. Never allow `git push --force` or pushes to `main`.

### Cost tracking

- Interactive: type `/cost` at the end of a session for the token count and cost of that session.
- Headless: read `total_cost_usd` and `usage` from the `--output-format json` result, one per iteration.
- Record each iteration's numbers in the wiki row next to the PR, so cost per capability is visible over time.

## Evidence that a migration works

Each PR carries:

- The e2e screenshots in `re-write/evidence/<change>/`, one per automated e2e scenario, named `<capability>--<scenario>.png`.
- `scenario-coverage-report.md` from the web gate: counts per capability and the status of each scenario.
- The test summary: WPF and web test counts, all passing.
- The manual rows the reviewer must walk by hand.
