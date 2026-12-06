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
- A delta would have to rename or drop an existing scenario, or remove a requirement. A MODIFIED requirement copies the
  whole block from the main spec, every scenario included. Retiring a scenario that the migration makes obsolete is the
  user's decision.
- The work would edit a protected file:
  - `WPF/ExpenseItDemo.Tests/SpecCoverageTests.cs` or `re-write/tests/ExpenseIt.Web.Tests/SpecCoverageTests.cs`;
  - `re-write/tests/ExpenseIt.Web.Tests/Harness/`;
  - `scripts/`;
  - the skill;
  - this doc;
  - `WPF/openspec/config.yaml`;
  - `AGENTS.md`.

  A gate or harness fix is its own change.
- A question only the user can answer. Headless runs can't ask: `AskUserQuestion` is denied.
- A merged PR never reached `blazor-rewrite`, or the check could not run (`scripts/check-stranded-prs.sh`, step 1 of
  the skill, exit 1 or 2). Land a stranded PR first with a cherry-pick PR, as `land-employee-directory` and
  `prepare-remaining-blazor-migrations` did.

## Capability order

Done by the first three changes: `application-shell`, `employee-profile`, `input-validation` (all its scenarios; the
dialog change still has to apply the number rule to the Cost column, which the "Rule usage" requirement names but no
scenario tests), `employee-directory`. Then change 4 below (`expense-line-items`, the dialog and the Ctrl+K command
bar), merged with PR #9.

Remaining, in dependency order:

| Order | Change | Capabilities | Notes |
|---|---|---|---|
| 4 | `migrate-expense-line-items-to-blazor-web` | `expense-line-items`, the dialog's read-only profile, the Ctrl+K command bar in `application-shell` | Creates the Create Expense Report dialog as a modal overlay (D1) and sets `MigrationStatus.CreateExpenseReportDialog` to true. Flips "Windows share one report", "Open the dialog from the button" and "Profile values carried into the dialog" to automated. Cost uses `NumberRule` without a length, and still accepts negative numbers (gap 6). Adds the Ctrl+K command bar (D3). Builds `CreateExpenseReportDialog` with the profile, the grid and Add Expense only, no empty placeholders ("no spec, no code"). Until change 6, Esc and the overlay's close button close it (D1) |
| 5 | `migrate-expense-totals-to-blazor-web` | `expense-totals` | Adds `ExpenseTotals.razor` and one line in the dialog. Keep the stale-total gap (gap 2) |
| 6 | `migrate-expense-report-submission-to-blazor-web` | `expense-report-submission` | Adds `ReportActions.razor` (OK and Cancel) and one line in the dialog. Cancel doesn't roll back (gap 3) |
| 7 | `migrate-expense-chart-to-blazor-web` | `expense-chart` | Adds `ChartPreview.razor` and one line in the dialog. Bars as plain HTML/CSS. MudBlazor charts only if they can show the same labels. Preview only, no chart window; the View Chart button is disabled (D2). The chart keeps following the grid's sort order (gap 10) |
| 8 | `migrate-ui-accessibility-to-blazor-web` | `ui-accessibility` | No access keys in the web app (D5): access-key scenarios become `wpf-only`, Ctrl+K gets "Go to ..." and "Add Expense" commands. Keep gap 7 (gap 8 stays on the desktop) |
| - | `remove-edit-box-control` ([#4](https://github.com/dertnius/OpenspecV1/pull/4)) | `edit-box-control` | Decided 2026-12-06: removed, not migrated. The library was unused. Nothing left to migrate |

### Decisions for the remaining changes

Decided by the user on 2026-12-06. Apply them as written: they are not open questions, and a change must not reopen
them. D5 was approved with `prepare-remaining-blazor-migrations` (see "Why D5" below).

| # | Decision | Effect on the specs and the web app |
|---|---|---|
| D1 | **The Create Expense Report dialog is a modal overlay** (`MudDialog`) on the main screen, not a separate page or route | The `application-shell` requirement "opens modally, owned by the main screen" already holds, so the dialog itself needs no delta. Esc and Cancel close the overlay |
| D2 | **No chart windows in the web app. The chart preview stays.** In the web app, the preview is shown on a View Chart button that is **disabled, with the tooltip "Not available in the web app"** (the same pattern the shell used for Create before migration) | `expense-chart` gets a delta: reword the "Chart window" requirement as "On the desktop, ...", and add a web scenario for the disabled button. "Open and close the chart window" and "Chart windows close with the dialog" become `wpf-only` rows with the reason "no chart windows in the web app" |
| D3 | **Ctrl+K opens a command bar** (like VS Code's command palette) with **Create Expense Report** as a command. Browsers reserve Ctrl+N, and the desktop shortcut Ctrl+Shift+C opens DevTools | Built from MudBlazor parts (`MudDialog` with `MudAutocomplete` or `MudList`), no new package. The `application-shell` delta keeps the scenario "Open the dialog with the keyboard shortcut" (Ctrl+Shift+C) as a `wpf-only` row and adds web scenarios, for example "Open the command bar with Ctrl+K" and "Create Expense Report from the command bar", each marked `web-only` in the WPF matrix |
| D4 | **Keep every known gap.** The web app rebuilds them as the specs pin them. A fix is its own change, for both apps | Gaps from `WPF/system.md`: 2 (Delete leaves the total stale) in `expense-totals`; 3 (Cancel doesn't undo edits) in `expense-report-submission`; 6 (negative costs accepted) in `expense-line-items`; 7 (validation message not visible) and 8 (Alt+C used twice in the dialog) in `ui-accessibility`; 10 (the chart follows the grid's sort order) in `expense-chart`. Gap 7 is already rebuilt on the main screen by `migrate-employee-profile-to-blazor-web` (red outline, empty helper line, tooltip shows the hint, not the message). The dialog's fields follow the same pattern |
| D5 | **No access keys in the web app** (option D below). Keyboard users reach every control with Tab, and the Ctrl+K command bar (D3) gets commands for the access keys' targets, for example "Go to Employee Number" and "Add Expense" | `ui-accessibility` gets a delta: the access-key requirements say "On the desktop, ...". Their scenarios, "Press Alt+C in the dialog" (gap 8) and Alt+V become `wpf-only` rows with the reason "no access keys in the web app (D5)". New command scenarios are `web-only` in the WPF matrix |

### Why D5: the access-key scheme

The `ui-accessibility` spec pins Alt+letter access keys: on the main screen F, H, E, N, C, M and R, plus C, X and A
inside the menus; in the dialog A, N, C (twice, gap 8), E, V, O; in the chart window C. Browsers see a key before the
page does. On Windows, Chrome and Edge use some Alt+letters themselves (Alt+F and Alt+E open the browser menu), and the
HTML `accesskey` modifier differs per browser (Alt in Chrome and Edge, Alt+Shift in Firefox). Headless Playwright has
no browser menu, so it can't show which keys the browser keeps.

| Option | Approach | Spec impact | Gap 8 (Alt+C twice) |
|---|---|---|---|
| A | Same Alt+letters, caught by a page-level key handler | None if every key reaches the page | Rebuilt as is |
| B | HTML `accesskey` attribute | Reword to "the browser's access-key modifier" | Differs per browser |
| C | Alt+Shift+letter in the web app | Delta: "In the web app, Alt+Shift+..." | Rebuilt with Alt+Shift+C |
| **D** | **No access keys in the web app: Tab order plus Ctrl+K commands (D3)** | Access-key scenarios become `wpf-only`; new command scenarios | `wpf-only` |

A, B and C depend on which Alt keys Chrome and Edge keep, and only a person at a real browser can see that. The user
does not run manual checks, so D was chosen: it is the only option whose every web scenario a headless e2e test can
prove. Change 8 needs no key check by a person and starts directly with its delta.

## Lessons from the first three changes

Each of these cost a retry in the first run. An unattended loop must handle them up front.

| Trap | Rule |
|---|---|
| `git add -A` swept in editor files (`re-write/.vscode/`) and a `Properties/Resources.Designer.cs` that the WPF build regenerates | Stage explicit paths only. Before committing, restore any tracked `Properties/*.Designer.cs` the build modified (`git checkout -- <file>`) |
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

### Lessons from the first headless run (change 4)

`migrate-expense-line-items-to-blazor-web` ran through `scripts/run-migration.sh` ($4.96, 136 turns, 13 minutes) and
12 of its tool calls were blocked by the allowlist.

| Trap | Rule |
|---|---|
| Calls with pipes (`\| tail`, `\| sort`), shell loops or variable assignments (`X=$(...)`) were blocked: every part of a compound command must match the allowlist | The skill asks for one plain command per Bash call and the Read, Grep and Glob tools instead of pipelines. The allowlist now has `tail`, `sort`, `uniq`, `wc` and `find` (without `-delete` or `-exec`) |
| The pre-flight was a shell loop, got blocked three times, and the run went on without it | The pre-flight is one command, `scripts/check-stranded-prs.sh`, and a gate: if it fails or can't run, the agent stops. The wrapper also runs it before starting `claude`, so a stranded PR costs nothing |
| `git clone -q <wiki>` didn't match the pattern `git clone <wiki> *`, so the wiki row was never written | The allowlist has both forms, and the skill names the exact clone command |
| Another session had uncommitted work in the same working tree; the agent's checkouts would carry it into the migration branch | The wrapper refuses to start when tracked files have uncommitted changes. Run it from a clean clone or `git worktree` |
| bash reads a script while it runs it, and the agent checks out other branches during the run, which can swap `run-migration.sh` on disk | The wrapper's body is a function, called on its last line together with `exit` |

### Lessons from the session and PR review (2026-12-06)

These come from a review of every session, every PR and the headless run of change 4. They were fixed by
`harden-headless-migration-run`.

| Trap | Rule |
|---|---|
| Git Bash turned the prompt `/migrate-capability-to-blazor ...` into `C:/Program Files/Git/migrate-capability-to-blazor ...` | The wrapper calls `claude` with `MSYS_NO_PATHCONV=1` |
| The run was reported `succeeded` although 12 calls were blocked, including gates | The wrapper judges the run itself (the **verdict**). A blocked gate command fails the run |
| `openspec validate` rejected a MODIFIED requirement that dropped a scenario. The agent removed and re-added the requirement, and edited the web coverage gate to accept it | Stop conditions for removed scenarios and requirements and for protected files. The verdict fails a run that does either |
| The agent's wiki commit failed: "Author identity unknown" (no global git identity, none in the clone) | The skill reads the repo's identity and sets it in the clone with `git -C <wiki> config` before committing |
| An untracked change folder from another session was in the tree. `openspec validate` and both coverage gates read open change folders | The wrapper refuses to start on untracked files under `WPF/openspec/changes/`. Run from a dedicated worktree |
| The overlay dialog put a second `.mud-select` with the same field in the DOM, and an older e2e test failed in strict mode | Scope locators: inside `.mud-dialog` for the dialog, outside it for the main screen |
| A headless run can't get an answer to a question, and an unattended run had no spending limit | `AskUserQuestion` is denied, and a question is a stop condition. `--max-budget-usd` caps each run (`MIGRATION_MAX_USD`, default 15) |
| Agents reached for `python` (exit 49 in 8 sessions) | No `python`, `py` or `jq` on this machine: use `node -e` or the dedicated tools |
| The project rules lived only in the skill and this doc | `WPF/openspec/config.yaml` has `context` and per-artifact `rules`. `openspec instructions` passes them to every artifact writer |

## Running it unattended

### One iteration with the skill

`WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md` holds the iteration as numbered steps. In Claude Code,
from `WPF/`:

```text
/migrate-capability-to-blazor expense-line-items
```

### The run plan: one headless run per capability

The remaining changes run headless, one at a time and in the order above. Run them from a dedicated worktree, so no
other session's work is in the tree:

```bash
git worktree add ../OpenspecV1-loop origin/blazor-rewrite
cd ../OpenspecV1-loop
scripts/run-migration.sh expense-totals
# after its PR is up: expense-report-submission, expense-chart, ui-accessibility
```

Archive each change right after its PR merges, before the next run starts. Otherwise the next delta is written against
an open delta, and the wrapper refuses to start.

The wrapper:

1. Checks, before anything costs money:
   - no tracked files have uncommitted changes, and no untracked files are under `WPF/openspec/changes/`;
   - `scripts/check-stranded-prs.sh` passes;
   - no change folder on `blazor-rewrite` belongs to a merged PR (merged but not archived).

   Otherwise it exits 2 without starting `claude`.
2. Runs `claude -p "/migrate-capability-to-blazor <cap>" --output-format json --max-budget-usd <usd>` from `WPF/`, with
   `MSYS_NO_PATHCONV=1`, and writes the result to `loop-run-<cap>.json` (git-ignored). Each run starts with a fresh
   context. The budget is `MIGRATION_MAX_USD`, default 15.
3. Passes the permissions on the command line: `--allowedTools` for what the skill runs (`openspec`, `dotnet`, git
   checkout/add/commit/fetch, `git push -u origin migrate-*`, `gh pr create/list/view`, the pre-flight script, the wiki
   clone and push, read-only helpers such as `tail`, `sort` and `find`, and the file tools), and `--disallowedTools`
   for force-push, pushes to `main`, `git reset --hard`, `gh pr merge`, `rm -rf`, `find -delete/-exec` and
   `AskUserQuestion`. Nothing is
   written to `.claude/settings.json`. A blocked call is refused and the agent carries on without it, so the skill
   treats a blocked gate as a stop condition.
4. After `claude` exits, judges the run (the **verdict**), independent of what the agent reported. The run fails if:
   - the allowlist blocked a gate command (`check-stranded-prs`, `openspec validate`, `dotnet build` or `test`,
     `git push`, `gh pr create`);
   - the branch changed a protected file (see "Stop conditions");
   - the change's delta has `## REMOVED Requirements`, or a MODIFIED requirement drops a scenario of the main spec.
5. Posts a **"Run cost" comment** on the change's PR: cost in USD, input, output, cache read and cache write tokens,
   turns, duration, succeeded or failed, the verdict, and the tool calls the allowlist blocked. It also adds the cost to
   the "Run cost" table on the wiki page "Blazor-Migration". A failed run or a failed verdict is reported too, and the
   script exits non-zero so a calling loop stops. Nothing is reverted: the PR stays open for review.

`scripts/run-migration.sh --report-only <result.json> <cap> [<branch> <base>]` prints the comment and the verdict for a
result file without posting anything. With a branch and a base, the verdict also checks the files and deltas.

Interactive alternative, for a single capability while watching: `/loop /migrate-capability-to-blazor next` in
Claude Code from `WPF/`. Each turn runs one iteration (`next` picks the first capability in the order above without
web rows). Its cost is only visible per session, with `/cost`.

### Cost tracking

- Each migration PR gets its exact cost as a comment from `scripts/run-migration.sh`, next to the evidence in its body.
- The wiki's "Run cost" table holds one row per change, so cost per capability is visible over time.
- The agent cannot read its own token counter: its PR body and final report carry no cost figure.

### Merging the stack

The agent never merges. The user reviews the stacked PRs together, then merges them bottom up with:

```bash
scripts/merge-stack.sh <pr-of-change-4> <pr-of-change-5> ...
```

For each PR the script merges `blazor-rewrite` into the PR branch (a normal merge and push), retargets the PR to
`blazor-rewrite`, squash-merges it, and checks that the squash commit is on `blazor-rewrite`. It stops at the first
problem. Retargeting first matters: GitHub never deletes a branch that an open PR uses as its base, so it never
retargets the child either, and the child would merge into a dead branch (as PR #6 did).

Review fixes in the middle of the stack: commit the fix on that PR's branch, then merge the branch upward into each
branch above it and push normally. Never rebase a pushed branch (no force-push).

## Evidence that a migration works

Each PR carries:

- The e2e screenshots in `re-write/evidence/<change>/`, one per automated e2e scenario, named `<capability>--<scenario>.png`.
- `scenario-coverage-report.md` from the web gate: counts per capability and the status of each scenario.
- The test summary: WPF and web test counts, all passing.
- The manual rows the reviewer must walk by hand.
