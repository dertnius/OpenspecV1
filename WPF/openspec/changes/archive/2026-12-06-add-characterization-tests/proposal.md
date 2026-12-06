# Proposal

## Why

The 10 baseline specs (54 requirements, 78 scenarios) describe what the WPF app does today, but nothing checks them.
Before the Blazor migration changes anything, we need a safety net that pins current behavior, known gaps included,
and a scenario list that each `migrate-<capability>-to-blazor-web` change can use as its acceptance checklist.

## What Changes

- Add an xUnit test project for the WPF app with **characterization tests**: they assert current behavior,
  including the documented gaps (for example, the total stays stale after a row is deleted).
- Name every test one-to-one after a spec scenario: `<capability> / <Scenario heading>`.
- Test in two layers:
  - **Model**: plain unit tests for `ExpenseReport`, `LineItem`, `LineItemCollection`, and the validation rules.
  - **Window (STA)**: create `MainWindow`, `CreateExpenseReportDialogBox`, and `ViewChartWindow` in-process on an
    STA thread, without showing them, and check bindings, resources, commands, and automation properties.
- Do not use UI automation that launches the app, and do not refactor production code into view models.
- Add a scenario coverage matrix. Every scenario is either automated (with its layer) or marked **manual** with a reason.
  A coverage test fails when a spec scenario has neither a test nor a manual entry.
- Document how to run the tests, and replace the "no test project yet" note in `AGENTS.md`.

## Capabilities

### New Capabilities

None. This change adds tests, not behavior.

### Modified Capabilities

The tests found two places where the code and the baseline specs disagree. The specs are updated to describe what the code does today:

- `expense-line-items`: "Grid column interaction". Sorting the grid also reorders the chart, because they share one view of the line items.
- `expense-chart`: "One bar per line item". Bars follow the grid's current order. Adds the scenario "Chart follows the grid's sort order".
- `edit-box-control`: "Value and editing state". `IsEditing` cannot be assigned as a property, but its dependency property is writable, and setting it directly does not show the editor. Adds the scenario "Editing state set directly".

## Impact

- **New project**: `WPF/ExpenseItDemo.Tests/` (`net10.0-windows`, `UseWPF`), referencing `ExpenseItDemo` and
  `EditBoxControlLibrary`.
- **New dependencies (need approval under the AGENTS.md "Ask first" rule)**: `xunit`, `xunit.runner.visualstudio`,
  `Microsoft.NET.Test.Sdk`. There is no STA helper package; the project uses its own STA fixture.
  The user approved these three packages on 2026-12-06. Copy this note into the MR description.
- **Production code**: one fix in `CreateExpenseReportDialogBox.cs`. The visual-tree search for a row's cells keeps looking past the first child, which removes the `CS0162` warning that failed `dotnet build -warnaserror`. Observable behavior is unchanged: Add Expense still selects the new row.
- **Docs**: `AGENTS.md` (test command), `WPF/system.md` (where the coverage matrix lives).
- **Prerequisite**: the .NET 10 SDK (10.0.404 is installed at `C:Program Filesdotnet`, which is not on the Git Bash PATH).
- **Blazor side**: the coverage matrix becomes the acceptance checklist for later bUnit tests. Writing bUnit tests is out of scope.
