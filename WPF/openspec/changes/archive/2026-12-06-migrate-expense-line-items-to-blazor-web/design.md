# Design

## Context

Builds on the three migrated changes: the main screen (`Home.razor`, `MainLayout.razor`), the scoped `ExpenseReport`
with its seed line items (`SeedData.CreateReport`), the ported `NumberRule`, and the buffered-field pattern of
`EmployeeProfile.razor`. In WPF, the dialog is `CreateExpenseReportDialogBox` with a `DataGrid` over `LineItems`
(three text columns, `CanUserAddRows="False"`, Cost with `NumberValidationRule` and `UpdateSourceTrigger=PropertyChanged`),
read-only text boxes for the profile, and an Add Expense handler that selects the new row and focuses its first cell.
The decisions D1 (modal overlay) and D3 (Ctrl+K command bar) in `docs/blazor-migration-loop.md` apply as written.

## Goals / Non-Goals

**Goals:**
- The dialog with its read-only profile, the grid and Add Expense, reachable from the button, the File menu and Ctrl+K.
- Same grid behavior as the desktop: seed rows, columns, in-place editing with the cost rule, Delete, sort without
  changing the report's order, column reorder and resize.
- Gaps carried over: 6 (negative costs accepted) and 7 (message hidden, red outline only).

**Non-Goals:**
- Totals, OK/Cancel, the chart preview: changes 5, 6 and 7. No empty placeholders for them ("no spec, no code").
- "First Esc cancels a cell edit" (`expense-report-submission`): change 6. Until then Esc closes the dialog (D1).
- Access keys and the other Ctrl+K commands: change 8 (D5).
- Typing into a focused cell to start editing (a WPF DataGrid habit no scenario pins).

## Decisions

### 1. The dialog is a `MudDialog` opened by one scoped command

`Components/CreateReport/CreateExpenseReportDialog.razor` holds the read-only profile, `ExpenseGrid` and Add Expense.
`CreateExpenseReportCommand` (scoped) opens it through `IDialogService` with the title "Create Expense Report",
`CloseButton` and `CloseOnEscapeKey` (D1). The button, the File menu item and the command bar all call it, so the three
entry points can't drift. The menu item starts the dialog without awaiting it (Lessons table).
`MigrationStatus.CreateExpenseReportDialog` becomes true, which enables the button and menu item and switches the
button's tooltip to "Opens a dialog for creating expense report".

### 2. The grid is a `MudDataGrid` with its own cell editing and selection

`MudDataGrid<LineItem>` over `Report.LineItems`, with `SortMode.Single`, `DragDropColumnReordering`,
`ColumnResizeMode.Column`. Its built-in sort works on a view, so the report's order stays unchanged. Each column is a
`PropertyColumn` (sortable by its property) with a `CellTemplate` that the grid component controls:

- Display: a focusable cell (`tabindex="0"`, `data-cell="<column>-<index>"`). Click or focus selects its row;
  Ctrl+click toggles a row in the selection; Shift+click selects the range in display order (desktop extended selection).
- Edit: double-click or F2 opens a `MudTextField` in the cell. Enter or leaving the cell ends the edit. Type and
  Description accept any text. Cost keeps the text in a buffer and writes to the item only when `new NumberRule()`
  passes; an invalid cost keeps the editor open with `Error="true"`, no helper text, and the message in a hidden
  element referenced by `aria-describedby` (gap 7, same as the profile).
- Delete: a key handler on the grid wrapper removes the selected items from the report when no cell is in edit mode.

Alternative: MudDataGrid's `EditMode.Cell`. Rejected because it renders every cell as an always-on input: there is no
"selected, not in edit mode" state for Delete, and MudBlazor writes invalid values (Lessons table).
Selection is kept in the component (not `SelectedItem`) because MudDataGrid's multi-select toggles on every click and
can't express Ctrl/Shift selection.

### 3. Add Expense selects and focuses the new row

The handler appends `new LineItem()` (defaults "(Expense type)", "(Description)", 0), selects it, and after the next
render focuses the new row's Expense type cell through a small JS module (`ExpenseGrid.razor.js`, `focusCell`).

### 4. Ctrl+K command bar

`Components/Commands/CommandBar.razor` sits in `MainLayout`. On first render it imports `CommandBar.razor.js`, which
adds a `keydown` listener on `document` for Ctrl+K (Cmd+K on macOS), calls `preventDefault` and invokes `.NET`. The
component opens `CommandBarDialog` (`MudDialog`, no header, top center, Esc closes) with a search field (autofocus) and a
`MudList` of the commands whose name contains the typed text. Enter runs the first listed command, a click runs that
command. The dialog closes with the chosen command's name, and `CommandBar` runs it. The only command for now is
"Create Expense Report"; change 8 adds more. A second Ctrl+K while the bar is open is ignored.
Alternative: `MudAutocomplete`. Rejected: its popover inside a dialog and its Enter handling add timing the e2e tests
would have to work around; a field plus a list is simpler and fully keyboard-reachable.

### 5. Retiring "Create is unavailable in the web app"

OpenSpec refuses a MODIFIED requirement that drops a scenario, so the requirement is REMOVED and re-ADDED as
"Open the Create Expense Report dialog" with the two other scenarios' headings unchanged. The WPF gate already skips
scenarios of REMOVED requirements; the web gate gets the same rule. The e2e test and both matrix rows of the retired
scenario go.

### 6. Test layers

| Scenario | Layer | Why |
|---|---|---|
| expense-line-items: Line item holds three fields, Edit a description, Non-numeric cost is rejected, Delete a row | unit (bUnit) | The outcome is the report's value or a row's markup |
| expense-line-items: Initial grid contents, Grid columns, Add a new expense row | e2e | What the user sees; focus needs a real browser |
| expense-line-items: Sort by cost | wpf-only | Needs the chart preview (change 7), which flips it to automated |
| application-shell: Windows share one report, Open the dialog from the button | e2e | Real dialog over the main screen |
| application-shell: Open the command bar with Ctrl+K, Create Expense Report from the command bar | e2e | Real key events |
| employee-profile: Profile values carried into the dialog | e2e | Main screen to dialog |

## Risks / Trade-offs

- [Ctrl+K is the browser's "search" shortcut in some browsers] → Pages can take it with `preventDefault` on `keydown`,
  as many web apps do. The e2e test proves it in Chromium.
- [Esc in a cell editor also closes the dialog] → Accepted until change 6 (D1). Leaving the cell first keeps the dialog.
- [Shift+click range uses the grid's display order] → Matches the desktop, where the selection follows the sorted view.
- [Focusing a cell through JS] → Covered by the e2e test "Add a new expense row" asserting the focused element.

## Migration Plan

The web app gains the dialog and the command bar. The WPF app is unchanged. Rollback: revert the PR.
