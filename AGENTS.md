# AGENTS.md

## Project

ExpenseIt is a small WPF expense-report sample app (.NET 10). On the `blazor-rewrite` branch it is being rewritten into a
Blazor web app with MudBlazor in `re-write/`.

Spec-driven development with OpenSpec: **no spec, no code.** The specs in `WPF/openspec/specs/` are the contract
for both apps. Do not change behavior a spec describes without a change that updates the spec.

## Commands

Run OpenSpec commands from `WPF/`, where the OpenSpec root lives.

- Specs and changes: `openspec list --specs`, `openspec list`, `openspec show <id> --type spec`
- Validate: `openspec validate <change> --strict` and `openspec validate --specs --strict`
- Build WPF: `dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror`. It needs the .NET 10 SDK and runs on Windows only.
- Build the Blazor app: `dotnet build re-write/ExpenseIt.Web.slnx -warnaserror` (Blazor Web App, Interactive Server, MudBlazor).
- Test: `dotnet test WPF/ExpenseItDemo.Tests`. These are xUnit characterization tests that run headless and show no window.
  - Each test is named `"<capability> / <Scenario>"`. `Gap=true` marks a test that pins a known bug.
  - `WPF/ExpenseItDemo.Tests/scenario-coverage.md` lists every scenario as automated, manual, or `web-only`.
    Walk the manual rows by hand.
  - `SpecCoverageTests` fails if a scenario in a spec, or in an open change's spec delta, has neither a test nor a row.
  - Filter: `--filter "Layer=model"`, `"Layer=window"`, `"Gap=true"`.
- UI tests and the WPF baseline: `powershell -File scripts/Run-WpfUiBaseline.ps1`. `WPF/ExpenseItDemo.UiTests` starts the
  real app and drives it with FlaUI (`Layer=ui`), so windows open and the keyboard is taken over for a few minutes. Keep
  the screen unlocked and turn on Do Not Disturb first.
  - Evidence goes to `EVIDENCE_DIR` (default `WPF/evidence/baseline`): one PNG per key step, `manifest.json`,
    `report.html`, `testrun.pdf`, and `full-run.mp4`. The video is git-ignored; attach it to the PR by hand.
  - ffmpeg is found through `FFMPEG_PATH`, then `PATH`. Without it the run has no video but still makes the PDF.
  - A row tested in both layers reads `automated: window, ui` in `scenario-coverage.md`.
- Test the Blazor app: `dotnet test re-write/ExpenseIt.Web.slnx` (build first). Add `-c Release` to build and test when the app is running locally, which locks `bin/Debug`. Same naming rule, layers `unit` (bUnit) and `e2e` (Playwright, headless Chromium against the built app).
  - Install Chromium once per machine: `powershell -File re-write/tests/ExpenseIt.Web.Tests/bin/Debug/net10.0/playwright.ps1 install chromium`.
  - `re-write/scenario-coverage.md` lists every scenario of each migrated capability as automated, manual, or `wpf-only`.
  - Evidence: set `EVIDENCE_DIR=re-write/evidence/<change>` and every e2e test saves a screenshot there, plus the coverage report.
- Migration loop for one capability, end to end: `docs/blazor-migration-loop.md`.
- Start another WPF repo's migration: `pwsh scripts/New-WpfMigrationAgentsMd.ps1 -Path <repo>` writes its `AGENTS.md`
  and `docs/wpf-web-migration.md` (GitLab wording, `-WebStack BlazorMudBlazor|Blazor|Other`, `-Force` to overwrite).
- Its `system.md`: `pwsh scripts/New-WpfSystemMd.ps1 -Path <repo> [-Eval]` writes `docs/wpf-inventory.json`, a
  `docs/system.md` skeleton with `FILL` holes and `docs/system-md-fill.md`; then its agent "follows docs/system-md-fill.md".
- Its baseline specs: `pwsh scripts/New-WpfBaselineSpecs.ps1 -Path <repo>` scaffolds the change `add-baseline-specs`,
  `docs/spec-trace.md` and the agent (`docs/spec-drafting.md`, or `copilot --agent spec-drafter`); `-Check` is its gate.
- Its characterization tests (any WPF repo with OpenSpec specs): `pwsh scripts/New-WpfCharacterizationTests.ps1 -Path <repo>
  [-AppProject <csproj>]` scaffolds `<App>.Tests` (harness, coverage gate, one skipped test per scenario, matrix) and the
  agent (`docs/characterization-testing.md`, or `copilot --agent test-writer`); `-Check` is its gate.
- Coverage: `dotnet test WPF/ExpenseItDemo.Tests -s WPF/ExpenseItDemo.Tests/coverage.runsettings`
  writes Cobertura XML to `TestResults/`. Every run also writes `scenario-coverage-report.md` next to the test DLL.
- Tooling: `dotnet` may not be on the Git Bash PATH. Use `"/c/Program Files/dotnet/dotnet.exe"`.
- Doc evals: `vally eval --eval-spec WPF/evals/main-window/eval.yaml --output-dir WPF/evals/results`.
  Set `EVALUATE_USE_HOST_COPILOT_HOME=1` first. View results with `vally serve WPF/evals/results`.

Before ticking a task done, run validate, build, and test.

## Workflow

1. **Explore:** read `WPF/openspec/specs/` and the open changes in `WPF/openspec/changes/` before touching code.
2. **Propose:** run `/openspec-propose <name>` (also invoked as `/opsx:propose`).
   It produces `proposal.md`, `design.md`, `tasks.md`, and spec deltas (ADDED/MODIFIED/REMOVED).
   Validate with `--strict`, then wait for human approval.
3. **Apply:** run `/openspec-apply-change <name>`. Implement the tasks in order, tick `- [x]` as you go, and stay in scope.
4. **Archive:** after merge, run `/openspec-archive-change <name>` to fold the deltas into the specs.

Migration order and per-screen loop: `docs/wpf-to-blazor-sequence.html`. Name each change `migrate-<capability>-to-blazor-web`.

## Layout

- `WPF/ExpenseItDemo/`: the WPF app. Its views are `MainWindow`, `CreateExpenseReportDialogBox`, and `ViewChartWindow`.
  Its model is `ExpenseReport`, `LineItem`, and `LineItemCollection`. Its validation rules are in `Validation/`.
- `WPF/ExpenseItDemo.Tests/`: characterization tests: `Harness/` (one STA app, `Seed.Reset()`), one class per capability.
- `WPF/ExpenseItDemo.UiTests/`: FlaUI UI tests against the real exe: `Harness/` (app session, evidence, video), one class
  per capability. `WPF/evidence/baseline/`: the committed WPF baseline.
- `WPF/openspec/`: OpenSpec root. It holds `config.yaml`, `specs/<capability>/spec.md` (10 baseline capabilities), and `changes/`.
- `WPF/system.md`: capability overview and known gaps. Read it before the specs.
- `WPF/evals/`: vally evals that check `system.md` against the code. `results/` is git-ignored.
- `re-write/`: the Blazor + MudBlazor app (target). `src/ExpenseIt.Web/` (`Model/`, `Data/`, `Components/`),
  `tests/ExpenseIt.Web.Tests/` (`Harness/`, `Unit/`, `E2E/`), `scenario-coverage.md`, and `evidence/<change>/`.
- `docs/`, `scripts/`, `db/`, `.devcontainer/`: process docs, helper scripts, SQL checks, and devcontainer setup.

## Conventions

- C# on .NET 10. WPF targets `net10.0-windows`. The Blazor UI uses **MudBlazor only**, with no other component libraries.
- Capability IDs are kebab-case noun phrases that name behavior, not classes, for example `expense-line-items`.
  Change names are kebab-case and start with a verb, for example `add-blazor-web-shell`.
- Every requirement uses SHALL/MUST and has at least one `#### Scenario:` with GIVEN/WHEN/THEN.
- Specs describe behavior only: no XAML, layout, colors, or class names.
  When a spec carries a WPF-only detail, a migration change modifies it.
- If code and spec disagree, fix the spec first through a change, never silently.
- Small fixes such as typos, formatting, and dependency bumps skip the proposal.
- Match the style of the file you are editing over any general preference.

## Boundaries

Always:
- Read a file before you edit it.
- Keep changes to what the task asks for. Mention other problems you notice instead of fixing them.
- Use one change per branch and per merge request (the remote is GitHub, so a PR), and link the change folder in it.

Ask first:
- Adding a NuGet or npm dependency, other than MudBlazor in `re-write/`.
- Changing `WPF/openspec/config.yaml`, CI configuration, or the devcontainer setup.
- Deleting files.

Never:
- Commit secrets. `.devcontainer/openspec-setup.env` is committed and must stay credential-free.
- Push to `main`, force-push, or rewrite history.
- Launch the WPF app by hand to verify behavior. Only `WPF/ExpenseItDemo.UiTests` launches it, through its tests
  or `scripts/Run-WpfUiBaseline.ps1`. The user walks the remaining manual scenarios by hand.
- Edit generated files: `bin/`, `obj/`, `Properties/*.Designer.cs`.

## More detail, loaded only when needed

- Migration sequence and roles: `docs/wpf-to-blazor-sequence.html`
- Capability overview, gaps, and unverified behavior: `WPF/system.md`
- Devcontainer and OpenSpec setup: `docs/openspec-quick-setup-devcontainer.md`
