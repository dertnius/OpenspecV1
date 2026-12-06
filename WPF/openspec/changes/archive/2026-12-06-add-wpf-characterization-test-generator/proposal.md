# Proposal

## Why

Three scripts now prepare another WPF repo for migration: `New-WpfMigrationAgentsMd.ps1` (`AGENTS.md` and the
playbook), `New-WpfSystemMd.ps1` (`docs/system.md` and the inventory) and `New-WpfBaselineSpecs.ps1` (the baseline
specs). Step 2 of the playbook's "Before the first migration", the characterization tests, has no support, and the
baseline-spec change named it as the follow-up. In ExpenseIt that step was the most hand work: a headless STA harness,
one test class per capability, a `scenario-coverage.md` row per scenario, the `SpecCoverageTests` gate and `Gap=true`
traits for the known bugs, across 9 capabilities and 77 scenarios. Every migration after it leans on that gate. The user asked on
2026-12-06 for a script that scaffolds the tests, as guidance for the order AGENTS.md -> system.md -> specs -> tests.

## What Changes

- New script `scripts/New-WpfCharacterizationTests.ps1` (PowerShell 7.2+, one self-contained file, the same
  conventions as the three existing generators). Two modes, like `New-WpfBaselineSpecs.ps1`.
  - **Draft** (`-Path <repo> [-AppProject <csproj>]`): generic for any WPF repo with OpenSpec specs (user's request,
    2026-12-06). It needs `openspec/specs/` not empty. The app project comes from `-AppProject`, else
    `docs/wpf-inventory.json`, else a scan for the one WPF `WinExe`/`Exe` project. `docs/spec-trace.md` is optional;
    when present, its gap rows pre-set the `Gap` trait. The test namespace is the `App` class's namespace plus
    `.Tests`, because a project's `RootNamespace` can differ from its code (ExpenseIt's does). It writes:
    - `<App>.Tests/<App>.Tests.csproj`: xUnit, `UseWPF`, the WPF project's target framework, a reference to the WPF
      project. The package versions are the ones this repo's `WPF/ExpenseItDemo.Tests` uses.
    - `<App>.Tests/Harness/`: `WpfApp.cs` (one STA `Application` per test process that loads resources and never
      shows a window), `WpfCollection.cs` (no parallel runs) and `HarnessSmokeTests.cs`, with the app's class and
      namespace from the inventory. Seed data stays app-specific: the agent writes `Harness/Seed.cs`.
    - `<App>.Tests/SpecCoverageTests.cs`: the gate from this repo, generalized (test project and spec paths found at
      run time, no ExpenseIt names). It reads main specs and open change deltas and writes
      `scenario-coverage-report.md`.
    - `<App>.Tests/<Capability>Tests.cs`: one class per spec, one `[Fact(DisplayName = "<cap> / <Scenario>",
      Skip = "FILL")]` per scenario with its GIVEN/WHEN/THEN as comments. A scenario that pins a gap (from
      `docs/spec-trace.md`) gets `[Trait("Gap", "true")]` already.
    - `<App>.Tests/scenario-coverage.md`: one row per scenario, status `FILL`.
    - `docs/characterization-testing.md` (the agent, for any agent) and `.github/agents/test-writer.agent.md` (the
      same agent as a GitHub Copilot custom agent), from one rule text, and a copy of the script in `scripts/`.
    - `-Force` adds stubs and rows only for scenarios that have neither a test nor a filled row; it never rewrites
      filled tests or rows.
  - **Check** (`-Path <repo> -Check`): the gate the agent runs until it passes. No `FILL` left in the test files or the
    matrix; no `Skip` left on a scenario test; every row is `automated: <layer>` or `manual`/`web-only` with a reason;
    every gap scenario in the trace has a `Gap=true` test or a manual row; `dotnet build -warnaserror` and
    `dotnet test` of the test project pass (which runs the coverage gate). Exit 3 with one line per failure.
- **The agent** ("test writer"): pins today's behavior, bugs included, never fixes app code or changes a spec. If a
  test shows a scenario is wrong, it stops on that scenario and lists it under "Spec mismatches" in
  `docs/characterization-testing.md` for a person to turn into a spec change (as ExpenseIt's gaps 10 and 11 were).
  Loop: one capability, fill its tests and rows, run `-Check`, fix. `model` layer first, `window` when the behavior
  lives in a view; `manual` only with a reason.
- Exit codes: 0 done / check passed; 1 refused to overwrite (`-Force`); 2 bad input; 3 check failed.
- `AGENTS.md` gets one line under Commands. `docs/` gets no new page; the wiki gets a "Preparing another WPF repo"
  page with the four-step order and one row on the Blazor-Migration page.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. Process tooling only. `.openspec.yaml` sets `skip_specs: true`.

## Impact

- **Users and apps**: none. No code in `WPF/ExpenseItDemo`, `re-write/` or the test projects of this repo changes.
- **Files**: `scripts/New-WpfCharacterizationTests.ps1` (new), `AGENTS.md` (one line).
- **Dependencies**: none in this repo. The generated test project references `xunit`, `xunit.runner.visualstudio`
  and `Microsoft.NET.Test.Sdk` in the target repo; the PR names that as the target repo's decision.
- **Tooling**: `pwsh` 7.2+, the .NET SDK of the target app (Windows, for `-Check`). SDK-style apps on
  `net6.0-windows` or later; older targets exit 2.
- **Out of scope**: FlaUI UI tests and the evidence baseline (`Run-WpfUiBaseline.ps1` stays ExpenseIt-specific);
  `Seed.cs` generation; the web shell; changing the other three generators; running the agent on a second repo
  (the self-test uses an ExpenseIt fixture only).
