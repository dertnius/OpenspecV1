# Tasks

## 1. Prerequisites and project setup

- [x] 1.1 Install the .NET 10 SDK (or switch to the devcontainer or a machine that has it), and verify that `dotnet --list-sdks` shows a 10.x SDK
- [x] 1.2 Get the user's approval for the new NuGet packages `xunit`, `xunit.runner.visualstudio` and `Microsoft.NET.Test.Sdk` (AGENTS.md "Ask first"), and verify that the approval is recorded in the MR description
- [x] 1.3 Create `WPF/ExpenseItDemo.Tests/ExpenseItDemo.Tests.csproj` (`net10.0-windows`, `UseWPF`, references to `ExpenseItDemo` and `EditBoxControlLibrary`), and verify that `dotnet build WPF/ExpenseItDemo.Tests -warnaserror` succeeds and `dotnet test` reports 0 tests

## 2. Test harness

- [x] 2.1 Add the `WpfApp` fixture and the `"WPF"` collection: one STA thread with a `Dispatcher`, one `App` with `InitializeComponent()` and no `Run()`, and a `RunOnUi(Action)` helper. Verify with a smoke test that resolves the `ExpenseData`, `Employees` and `CostCenters` resources and constructs `MainWindow` without showing it
- [x] 2.2 Add a seed-reset helper that restores `ExpenseData` (alias, employee number, cost center, the five line items) before each window test, and verify with two smoke tests that mutate the data that they pass in either order
- [x] 2.3 Add `SpecCoverageTests`. It finds `openspec/specs` by walking up from the test assembly, collects every `#### Scenario:` heading as `<capability> / <heading>`, and fails for any heading that has neither a test `DisplayName` nor a manual row in `scenario-coverage.md`. Verify that it fails now and lists all 78 scenarios
- [x] 2.4 Create `ExpenseItDemo.Tests/scenario-coverage.md` with all 78 scenarios and the initial layer from design.md Decision 6, with a reason on every manual row. Verify that `SpecCoverageTests` now reports only the automated rows that have no test yet

## 3. Model-layer tests

- [x] 3.1 `InputValidationTests`: the 10 rule scenarios (email single/list/surrounding text/invalid; number integer/negative/non-number; fixed length wrong/sign/correct), calling `Validate()` directly. Verify that they pass and have `DisplayName`s matching the specs
- [x] 3.2 `ExpenseTotalsTests` model scenarios: seed total 277, edit a cost, delete a row (`Gap=true`: the total stays 277), add a zero-cost item. Verify that they pass
- [x] 3.3 `ExpenseLineItemsTests` model scenarios: line item fields and seed items (from the `ExpenseData` resource). Verify that they pass
- [x] 3.4 `ApplicationShellTests`, the shortcut scenario: `CreateExpenseReportCommand.InputGestures` contains Ctrl+Shift+C. Verify that it passes, and mark the modal-dialog part manual in the matrix

## 4. Window-layer tests (STA)

- [x] 4.1 `EmployeeDirectoryTests`: contents, initial filter FTE, CSG shows only Amy E. Alberts, Vendor shows only Stefan Hesse (raise `GotKeyboardFocus` on the radio button), and selection is display-only. Verify that they pass
- [x] 4.2 `EmployeeProfileTests`: all 8 scenarios through bindings (`UpdateSource`, `Validation.GetHasError`, ToolTip and automation help text, profile values carried into the dialog). Verify that they pass
- [x] 4.3 `InputValidationTests` window scenario: the employee number binding uses the fixed-length-5 rule. Verify that it passes
- [x] 4.4 `ExpenseLineItemsTests` window scenarios: grid columns, Add Expense adds a zero-cost row (raise `ClickEvent`), edit a description, and non-numeric cost rejected. Verify that they pass
- [x] 4.5 `ExpenseTotalsTests` and `ExpenseChartTests` window scenarios: the chart follows a cost change, the seed chart has 5 bars, and the preview reflects new items. Verify that they pass
- [x] 4.6 `ApplicationShellTests` window scenarios: launch state, shared report, File and Help menu items, the button's command, and Exit closes the window. Verify that they pass
- [x] 4.7 `EditBoxControlTests`: initial state, no default template, and template contract (Debug build). Verify that they pass and that the Debug-only assumption is noted in the test
- [x] 4.8 `UiAccessibilityTests`: automation names (email field, cost center items), validation help text for an invalid employee number, and the create button's tooltip. Verify that they pass
- [x] 4.9 Update `scenario-coverage.md` for any scenario moved to manual during group 4, with the reason. Verify that `SpecCoverageTests` passes with zero uncovered scenarios

## 5. Documentation

- [x] 5.1 In `AGENTS.md` (Commands), replace the "no test project yet" note with `dotnet test WPF/ExpenseItDemo.Tests`, and point to `scenario-coverage.md` as the manual checklist. Verify that the command runs as written
- [x] 5.2 In `WPF/system.md` (Next steps), note the test project, the matrix, and the `Gap=true` trait. Resolve any "Unverified at runtime" items the tests settled. Verify that `openspec validate --specs --strict` still passes

## 6. Integration check

- [x] 6.1 Run `dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror`, `dotnet test WPF/ExpenseItDemo.Tests` (all green, no window shown) and `openspec validate add-characterization-tests --strict`, and verify that all three succeed

## 7. Spec updates from the test findings

- [x] 7.1 Fix `CS0162` in `CreateExpenseReportDialogBox.cs` (the visual-tree search returned after the first child), and verify that `dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror` succeeds and "Add a new expense row" still passes
- [x] 7.2 Add MODIFIED deltas for `expense-line-items`, `expense-chart` and `edit-box-control` that describe today's sort and `IsEditing` behavior, and verify that `openspec validate add-characterization-tests --strict` passes
- [x] 7.3 Make `SpecCoverageTests` also read the spec deltas of open changes. Name the sort test after its scenario, add tests for "Chart follows the grid's sort order" and "Editing state set directly", and verify that `dotnet test WPF/ExpenseItDemo.Tests` passes with zero uncovered scenarios

## Workflow follow-up

- Open one GitLab MR for this change, link the change folder, and list the manual scenarios for the reviewer.
- After merge, archive with `/openspec-archive-change add-characterization-tests`.
