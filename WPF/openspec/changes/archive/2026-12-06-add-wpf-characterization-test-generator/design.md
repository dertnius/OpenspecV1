# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- Inputs come from the earlier steps: `docs/wpf-inventory.json` (`schemaVersion` 1: `projects` with `file`,
  `rootNamespace`, `targetFramework`; `startup`), `docs/system.md` (numbered gaps) and `docs/spec-trace.md` (each gap
  traced to a `capability / requirement / scenario`). The specs are read from `openspec/specs/` after
  `add-baseline-specs` is archived.
- This repo's `WPF/ExpenseItDemo.Tests` is the reference: `Harness/WpfApp.cs`, `WpfCollection.cs`, `Seed.cs`,
  `SpecCoverageTests.cs`, `scenario-coverage.md`, one class per capability, `Layer` and `Gap` traits.
- Only `Seed.cs` and the test bodies are app-specific. Everything else is mechanical.

## Decisions

### 1. Scaffold, agent, check: the same split as the baseline specs

```
  pwsh New-WpfCharacterizationTests.ps1 -Path <repo>        (draft, deterministic)
        +--> <App>.Tests/ csproj, Harness/, SpecCoverageTests.cs
        +--> <App>.Tests/<Cap>Tests.cs        one Skip="FILL" fact per scenario, Gap traits set
        +--> <App>.Tests/scenario-coverage.md one FILL row per scenario
        +--> docs/characterization-testing.md, .github/agents/test-writer.agent.md
                     |
  agent loop: one capability -> Seed, test bodies, rows -> -Check -> fix
                     |
  pwsh New-WpfCharacterizationTests.ps1 -Path <repo> -Check   (exit 0 = done; a person reviews the MR)
```

The script never guesses test code; the agent never edits the scaffold's harness or the gate.

### 2. Templates are copied from this repo's test project, generalized

`WpfApp.cs`, `WpfCollection.cs` and `SpecCoverageTests.cs` are embedded in the script as here-strings, derived from
`WPF/ExpenseItDemo.Tests`, with `{{Namespace}}` and `{{AppClass}}` tokens. `SpecCoverageTests` finds the OpenSpec root
by walking up to `openspec/specs` and the matrix next to its own project, and keeps the `ui` layer read from a sibling
`<App>.UiTests` folder when one exists. A task checks that the generated gate gives the same result as this repo's
gate on the ExpenseIt fixture.

### 3. Placeholder tests are skipped, not failing

A `Skip = "FILL"` fact builds while the agent works capability by capability, and the capability's own tests can go
green one at a time. The coverage gate stays strict: it fails while any row is `FILL`, so CI never passes a half-done
scaffold. `-Check` treats any `Skip` on a scenario test as unfinished and reports failing tests by name from a TRX
log, one line each.

### 4. Spec mismatches stop, they do not get "fixed"

When the app contradicts a scenario, the agent neither changes the spec nor the app. It writes the scenario under
"Spec mismatches" in `docs/characterization-testing.md`, leaves the row `FILL`, and `-Check` keeps failing on it, so a
person decides (a spec change, as `add-characterization-tests` did in ExpenseIt).

### 5. Determinism and refusal

UTF-8 without BOM, LF, no timestamps or absolute paths. Draft refuses (exit 1) when the test project, either docs
file or the agent file exists, unless `-Force`. With `-Force`, harness, gate and csproj are written only when missing,
a class gets stubs appended only for scenarios with neither a test nor a filled matrix row, filled matrix rows are kept
by key, and the agent files are re-written.

### 6. Generic inputs

The script runs on any WPF repo with OpenSpec specs, not only one prepared by the three earlier scripts. The inventory
and the trace improve the result (startup project, `Gap` traits) but are optional; `-AppProject` settles a repo with
several WPF apps. The test namespace follows the `App` class, not `RootNamespace`, which ExpenseIt shows can differ.

## Risks / Trade-offs

- The headless harness fits apps whose `App` loads resources in `InitializeComponent` without side effects. An app
  that opens a database or a window in `OnStartup` needs a hand-made harness; the agent's rules say so and the PR
  lists it as a known limit.
- `-Check` runs `dotnet test`, so it needs Windows. Draft mode runs anywhere.
