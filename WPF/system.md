# System Overview - ExpenseIt (WPF)

Capability inventory for this repository, derived from the code as it stands. Each
capability ID is the folder name of its baseline spec, `openspec/specs/<capability-id>/spec.md`.
The specs are the detailed source of truth. This file is the overview.

## Naming convention

- Capability IDs are **kebab-case**: lowercase ASCII, words joined by `-`, no
  underscores, dots, or digits at the start (`expense-chart`, not `ExpenseChart`
  or `expense_chart`).
- Name the **behavior or domain**, not the class or window
  (`expense-line-items`, not `create-expense-report-dialog-box`).
- Use a noun phrase. Use 2-3 words, starting with the domain word
  (`expense-*`, `employee-*`).
- Each ID covers one cohesive set of requirements. Cross-cutting concerns such as
  validation and accessibility get their own ID instead of being repeated.
- Change names (in `openspec/changes/`) are also kebab-case, but start with a verb:
  `add-expense-deletion`, `fix-edit-box-template`.

## Solution layout

```
+---------------------------------------------------------------+
|  ExpenseItDemo  (WinExe, net10.0-windows, assembly ExpenseIt9)|
|                                                               |
|   App.xaml  -- in-memory data: ExpenseData, CostCenters,      |
|                Employees (XmlDataProvider), chart template    |
|      |                                                        |
|      v  StartupUri                                            |
|   MainWindow --(Ctrl+Shift+C / File menu)--> CreateExpense-   |
|      |                                       ReportDialogBox  |
|      |                                            |           |
|      | DataContext = ExpenseData (shared)         v           |
|      +------------------------------------> ViewChartWindow   |
|                                                               |
|   Model: ExpenseReport -> LineItemCollection -> LineItem      |
|   Validation: EmailValidationRule, NumberValidationRule       |
|   Styles.xaml: shared visual resources                        |
+-------------------------------+-------------------------------+
                                | ProjectReference (unused)
                                v
+---------------------------------------------------------------+
|  EditBoxControlLibrary  (library)                             |
|   EditBox (Control) + EditBoxAdorner                          |
|   Themes/Generic.xaml  (empty)                                |
+---------------------------------------------------------------+
```

Persistence: none. All data comes from XAML resources and is lost when the app exits.

## Capability map

| # | Capability ID              | Summary                                                        | Main sources |
|---|----------------------------|----------------------------------------------------------------|--------------|
| 1 | `application-shell`        | Startup window, menu, routed commands, shortcuts, About, Exit  | `App.xaml`, `MainWindow.*` |
| 2 | `employee-profile`         | Enter the report owner's email alias, employee number, cost center | `MainWindow.xaml`, `ExpenseReport.cs` |
| 3 | `employee-directory`       | Filter and list employees by type (FTE / CSG / Vendor)         | `MainWindow.cs` (`RefreshEmployeeList`), `App.xaml` |
| 4 | `expense-line-items`       | Show, add, edit, delete (Delete key), and sort expense rows    | `CreateExpenseReportDialogBox.*`, `LineItem*.cs` |
| 5 | `expense-totals`           | Sum of costs, refreshed on cost change (not on row removal)    | `ExpenseReport.cs`, `LineItemCollection.cs` |
| 6 | `expense-report-submission`| Accept with OK (blocked by errors) or discard with Cancel      | `CreateExpenseReportDialogBox.cs` |
| 7 | `expense-chart`            | Bar chart of line items: small preview and a separate window   | `ViewChartWindow.*`, `App.xaml`, `Styles.xaml` |
| 8 | `input-validation`         | Email and numeric (optionally fixed-length) validation rules   | `Validation/*.cs` |
| 9 | `ui-accessibility`         | Automation names, access keys, tooltips, keyboard navigation, high-contrast colors | all `.xaml` |
| 10| `edit-box-control`         | Reusable control that switches between view and edit modes inside a ListView | `EditBoxControlLibrary/*` |

## Capabilities

### 1. `application-shell`
- Starts on `MainWindow`, centered on screen, minimum size 480x260.
- File menu: **Create Expense Report...** (`Ctrl+Shift+C`) and **Exit**. Help menu: **About**.
- About shows an information message box. Exit closes the main window.
- The Create command opens `CreateExpenseReportDialogBox` as a modal dialog owned by the main window.

### 2. `employee-profile`
- Fields: Email (`Alias`), Employee Number, Cost Center (combo bound to `CostCenters`, value = `@Number`).
- Fields are bound two-way to the shared `ExpenseData` with `UpdateSourceTrigger=PropertyChanged`.
  A value that fails validation is **not** written to the report, which keeps its last valid value.
- An invalid field shows only the default red border. Its tooltip keeps the normal hint, such as "Enter email."
  The error message is exposed only as automation help text.
- The dialog shows the values again as **read-only**. Cost Center appears there as its number, such as `4032`.
- Seed data: `Someone@example.com`, `57304`, cost center `4032` (Sales).

### 3. `employee-directory`
- Seed directory (Name / Type / EmployeeNumber):
  - FTE: Terry Adams / 1, Claire O'Donnell / 12345, Palle Peterson / 5678.
  - CSG: Amy E. Alberts / 99222.
  - Vendor: Stefan Hesse / `-`.
- Radio group FTE / CSG / Vendor. On startup, FTE is selected.
- When a radio button gets keyboard focus, it is checked and the list is filtered with the XPath
  `/Employees/Employee[@Type='<type>']`.
- Selecting an employee in the list does **not** change the report (display only).

### 4. `expense-line-items`
- Seed line items, in order (Type / Description / Cost): Meal / Mexican Lunch / 12, Meal / Italian Dinner / 45,
  Education / Developer Conference / 90, Travel / Taxi / 70, Travel / Hotel / 60. That is 5 items with a total of **277**.
- A DataGrid lists `LineItems` with the columns Expense type, Description, and Cost. Columns are not auto-generated and the grid has no built-in add row.
- **Add Expense** appends a `LineItem` with defaults `(Expense type)`, `(Description)`, `0`.
  It then selects the new row and focuses its first cell.
- The Delete key removes the selected rows (DataGrid default). Columns can be sorted, reordered, and resized.

### 5. `expense-totals`
- `TotalExpenses` is the sum of `Cost`, recalculated every time it is read. A newly opened window
  therefore always shows the correct total.
- A change to an item's `Cost` raises `TotalExpenses` changed, which refreshes the open dialog and chart windows.
- Adding or removing a row does **not** raise it. After a Delete, open windows show the old total until a cost
  changes or the window is reopened. Adding a row is harmless, because new rows cost 0.

### 6. `expense-report-submission`
- **OK** checks the DataGrid's visual tree for validation errors.
  - If there are errors, it shows "Please, fix the errors." and the dialog stays open.
  - If there are none, it shows "Expense Report Created!" and closes with `DialogResult = true`.
- **Cancel** / Esc sets `DialogResult = false`. While a cell is being edited, the first Esc only cancels that cell edit.
  Edits, including added or deleted rows, are **not** rolled back, because the data is the shared in-memory instance.
- OK is the default button, but Enter only triggers it when the focused control doesn't handle Enter itself.
  With Add Expense or View Chart focused, Enter activates that button instead.
- Nothing is saved, sent, or reset.

### 7. `expense-chart`
- A bar per line item, in collection order. Sorting the grid doesn't change the chart.
- Each bar's height is set to `Cost`, and then the whole chart is scaled to fit its area, so heights are *proportional* to cost.
  Each bar has a description and a cost label (`ExpenseChartBar` template).
- A small preview (at most 100x70) is embedded in the **View Chart** button.
- Every View Chart click opens a **new** modeless `ViewChartWindow`, titled "ViewChartWindow" and sized 300x300.
  The window shows the chart, the total, and a Close (Esc) button.
- The window is owned by the dialog, so it closes when the dialog closes.

### 8. `input-validation`
- `EmailValidationRule`: the regex is **not anchored**. Any value that *contains* `name@domain.tld` passes,
  including `mail me at a@b.com please` and lists separated by `,` or `;`.
  On failure it returns `"<value> is not a valid email address."`.
- `NumberValidationRule`: requires `int.TryParse` to succeed. Surrounding whitespace and a sign are allowed, so negative values pass.
  The optional `IsFixedLength` + `Length` check counts raw characters, so `-1234` passes a length of 5.
- Usage: Email uses the email rule. Employee Number uses the number rule with a length of 5. Cost uses the number rule without a length.

### 9. `ui-accessibility`
- `AutomationProperties.Name` on inputs, lists, grid, and chart. Cost center and employee items are named too.
- Access keys:
  - Main window: menus `_File` and `_Help`, and labels `_Email`, `Employee _Number`, `_Cost Center`, `E_mployees`, `Create Expense _Report`.
  - Dialog: `Email _Alias`, `Employee _Number`, `_Cost Center`, `Add _Expense`, `_View Chart`, `_OK`, `_Cancel`.
  - Chart window: `_Close`.
- In the dialog, Alt+C is shared by Cost Center and Cancel, so it moves focus between them and does not cancel.
- Every control in the window content has a tooltip. Menu items do not.
- The radio group uses `TabNavigation=Once` with arrow navigation that wraps around.
- In high-contrast mode, the system colors replace the grid, header, cell, chart, and input colors.
  Employee list items get a dotted focus rectangle.

### 10. `edit-box-control`
- `EditBox` has `Value` (object, default null) and `IsEditing` (bool, default false; read-only to callers) dependency properties.
- **No default template.** Without a template from the consumer it renders nothing and never edits.
  A consumer template must contain a `TextBlock` named `PART_TextBlockPart`, and the control must sit inside a `ListViewItem`.
- Edit mode starts on a left-button release over the control (unhandled) in either case:
  - The mouse entered while the row was already selected.
  - An earlier release happened over the selected row, so the first click selects the row and the second edits it.

  In both cases the mouse must not have left the control in between. Right and middle clicks are ignored.
- The editing `TextBox` lives in an adorner (`EditBoxAdorner`) over `PART_TextBlockPart`. It is bound two-way to that
  TextBlock's `Text` and updated on every keystroke.
- Edit mode ends on any of these:
  - Enter or F2.
  - Lost focus.
  - The mouse wheel over the ListView.
  - The ListView scrolling while the left button is held.
  - A ListView or column size change.

  Esc does not revert the edit.

## Gaps and inconsistencies to settle in the specs

These are places where it is unclear what the system *should* do. Per AGENTS.md, decide the spec first.

1. **`edit-box-control` is unused and renders nothing.** `Themes/Generic.xaml` is empty, so there is
   no default template and the control draws nothing and never edits. It can only be used with a template
   supplied by the consumer. ExpenseItDemo references the project but never uses the control. Keep it, fix it, or remove it?
2. **Removing a row leaves the total stale.** The Delete key removes rows (DataGrid default), but
   `TotalExpenses` is only raised when a `Cost` changes, not when the collection changes.
3. **Cancel doesn't cancel.** The dialog edits the shared `ExpenseData` directly.
4. **Employee selection is decorative.** The list does not bind to `Alias`, `EmployeeNumber`, or `CostCenter`.
5. **The README is out of date.** It mentions XBAP and browser deployment, but the app is a standalone `WinExe` on .NET 10.
6. **Negative costs are accepted.** `NumberValidationRule` allows any int, which also feeds a negative value to the
   chart bar's `Height`. How that renders has not been verified.
7. **Validation messages are not visible.** A locally set `ToolTip` overrides the style trigger that would
   show the error text, so users only see a red border. The message is exposed only as automation help text.
8. **Alt+C is used twice in the dialog** (the Cost Center label and Cancel), so it moves focus instead of cancelling.
9. ~~**No tests.**~~ Resolved: `ExpenseItDemo.Tests` holds characterization tests for 64 of 80 scenarios (see Next steps).
10. **Sorting the grid re-sorts the chart.** The grid, the chart preview and chart windows share one view of
    `LineItems`, so sorting by a column reorders the bars too. Found by the tests. The specs now describe this
    (change `add-characterization-tests`). Whether the chart *should* keep line item order is still open.
11. **`EditBox.IsEditing` is writable by callers.** Only the CLR setter is private. The dependency property is
    registered as an ordinary writable property, so `SetValue(EditBox.IsEditingProperty, true)` works and skips showing
    the editor. Found by the tests. The spec now describes this; whether to make it read-only is still open.

## Next steps

- [x] Baseline specs written in `openspec/specs/<capability-id>/spec.md`. There are 10 capabilities with 54 requirements in total, reviewed against the code, describing
  current behavior as is (gaps included). They pass `openspec validate --specs --strict`.
- [x] Characterization tests in `ExpenseItDemo.Tests` (change `add-characterization-tests`), with one test per
  scenario named `"<capability> / <Scenario>"`. 64 of 80 scenarios are automated and 16 are manual; `scenario-coverage.md`
  lists each one with its reason. Tests that pin a gap carry `Gap=true`, and a fix change flips them along with the spec.
- [x] Blazor entry screen in `re-write/` (changes `add-blazor-web-shell`, `migrate-employee-profile-to-blazor-web`,
  `migrate-employee-directory-to-blazor-web`): `application-shell`, `employee-profile`, `input-validation` and
  `employee-directory` are migrated, with gaps 4 and 7 carried over. `re-write/scenario-coverage.md` tracks the web
  scenarios; `docs/blazor-migration-loop.md` describes the loop for the remaining capabilities.
- Then open one change per gap in its own kebab-case folder, for example `fix-edit-box-template`,
  `fix-total-on-row-removal`, or `show-validation-messages`.
- Unverified at runtime (check by running the app):
  - Whether Alt+M does anything, since the Employees label targets a non-focusable panel.
  - Whether Alt+V opens the chart or only focuses its button.
  - How a negative bar renders.
  - Whether Add Expense focuses the right row when the grid is sorted.
