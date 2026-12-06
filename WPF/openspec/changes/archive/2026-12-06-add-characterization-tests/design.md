# Design

## Context

See proposal.md for why. Constraints that shape the approach:

- `MainWindow` and the dialog are code-behind with no view model. Logic sits in private handlers
  (`RefreshEmployeeList`, `addExpenseButton_Click`, `okButton_Click`) and XAML bindings.
- Seed data lives in `App.xaml` resources: `ExpenseData` (an `ExpenseReport`), `Employees` and `CostCenters`
  (`XmlDataProvider`). Windows resolve them with `StaticResource`, so a window cannot be built without the app's resources.
- `App.xaml` sets `StartupUri`, which applies only when `Run()` is called.
- WPF objects must be created and used on one STA thread, and only one `Application` may exist per process.
- `okButton_Click` sets `DialogResult`, which throws unless the dialog was opened with `ShowDialog()`.
- AGENTS.md forbids launching the app to verify behavior.

## Goals / Non-Goals

**Goals:**
- Every one of the 78 spec scenarios maps to exactly one entry: an automated test or a manual reason.
- The tests run headless in-process with `dotnet test`. No window is shown and no exe is launched.
- Tests read as the spec: one test per scenario, named after it.

**Non-Goals:**
- Fixing the gaps the specs document. Tests pin them; a later change fixes the gap and updates spec and test together.
- Code coverage targets.
- bUnit or Blazor tests.
- Simulating mouse, keyboard focus, rendering, or modal dialogs.

## Decisions

### 1. xUnit with an in-house STA fixture

Use xUnit v2 with `xunit.runner.visualstudio` and `Microsoft.NET.Test.Sdk`.
Window tests run through a shared `WpfApp` fixture. It starts one STA thread with a `Dispatcher`, creates `new App()`,
and calls `InitializeComponent()` to load the resources without `Run()`, so no main window appears.
Each test marshals its body to that thread with `Dispatcher.Invoke`.

- *Alternative: the `Xunit.StaFact` package.* It is cleaner, but it is one more dependency to approve,
  and it still needs one shared `Application`.
- *Alternative: MSTest's `[STATestMethod]`.* It works too. xUnit is chosen to match the default for new .NET test projects
  and the later bUnit side, which is xUnit-first.

All window tests share one xUnit collection, so they never run in parallel against the single `Application`.
Model tests stay in parallel collections.

### 2. Characterization, not correctness

Assertions follow the spec text, including gaps. For example, `expense-totals / Delete a row` asserts that
`TotalExpenses` still equals 277 after `LineItems.RemoveAt(0)`.
A gap test carries the trait `Gap=true`, so a later fix change can find the tests it must flip.

### 3. Naming and traceability

- One test class per capability, for example `ExpenseTotalsTests`.
- One `[Fact]` per scenario. `DisplayName` is `"<capability> / <Scenario heading>"`, copied exactly from the spec.
- Method names are the PascalCase form of the heading.

### 4. Coverage matrix plus a coverage test

`ExpenseItDemo.Tests/scenario-coverage.md` lists every scenario as `automated: model`, `automated: window`, or
`manual: <reason>`.
`SpecCoverageTests` parses `openspec/specs/*/spec.md` for `#### Scenario:` headings and fails when a heading is missing:
neither a test `DisplayName` (found by reflection) nor a manual row in the matrix covers it.
This keeps the matrix honest when a spec changes. Later, it becomes the Blazor acceptance checklist.

### 5. Reaching private behavior without changing production code

- Trigger handlers by raising the routed event the XAML wires: `ButtonBase.ClickEvent`, and
  `Keyboard.GotKeyboardFocusEvent` with `KeyboardFocusChangedEventArgs`.
- Find elements with `FindName`, or by walking the logical tree.
- Push edits through bindings: set `TextBox.Text`, then call `GetBindingExpression(...).UpdateSource()`.
- Read validation state with `Validation.GetHasError` and `Validation.GetErrors`.
- No `InternalsVisibleTo`, and no production edits.
- *Alternative: refactor to view models (option C).* Rejected: it changes an app that is being replaced,
  and the tests would then characterize the refactor, not the shipped code.

### 6. Initial layer assignment

This is the starting point for the matrix. The tasks may move a scenario to manual if the window layer proves unreliable.

| Capability | Model | Window | Manual (reason) |
|---|---|---|---|
| input-validation (11) | 10 rule scenarios | Employee number uses fixed length | none |
| expense-totals (5) | seed total, edit cost, delete (gap), add zero | chart follows the change | none |
| expense-line-items (8) | fields, seed items | columns, add row, edit description, non-numeric cost | delete row and sort (need DataGrid input) |
| employee-directory (6) | none | contents, CSG, Vendor, initial filter, selection | arrow keys (focus navigation) |
| employee-profile (8) | none | all 8 | none |
| application-shell (9) | shortcut gesture | launch, shared report, File and Help menus, button command, exit | not persisted (needs a restart), About (blocks in a MessageBox) |
| expense-chart (5) | none | seed chart, preview, cost change | open/close window, close with dialog (need `Show`/`ShowDialog`) |
| expense-report-submission (6) | none | none | all 6 (`DialogResult` needs `ShowDialog`) |
| edit-box-control (9) | none | initial state, no template, template contract | 6 mouse/keyboard interaction scenarios |
| ui-accessibility (11) | none | automation names (2), validation help text, tooltip | access keys (4), radio wrap, high contrast (2) |

The estimated result is about 17 model, 33 window, and 28 manual scenarios.

## Risks / Trade-offs

- **[Bindings and validation can need layout before they settle]** → Call `UpdateLayout()` on the window, then
  `Dispatcher.Invoke(..., DispatcherPriority.ContextIdle)`. If a scenario stays flaky, move it to manual with the reason.
- **[Shared `App` resources are mutable: `ExpenseData` is one instance]** → Window tests snapshot and restore the seed
  report, or each test builds its window and then resets `ExpenseData` from a fresh `App` resource copy.
  The order of window tests must not matter.
- **[`EditBox` asserts with `Debug.Assert`, which fails differently in Debug and Release]** → The template-contract
  tests run in the Debug configuration and assert the observable outcome described in the spec.
- **[No .NET SDK on this machine]** → Tests can be written but not run here. The first task installs the SDK,
  or the work moves to the devcontainer or another machine.
- **[The coverage test reads spec files by relative path]** → It locates `openspec/` by walking up from the test
  assembly's directory, and fails with a clear message if it is not found.

## Migration Plan

Additive only: a new project and doc edits. To roll back, delete `ExpenseItDemo.Tests/` and revert the doc edits.

## Open Questions

- Should CI (GitLab) run `dotnet test` on a Windows runner? That can be decided when CI exists. It doesn't change the tests.
