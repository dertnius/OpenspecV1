# Proposal

## Why

The web app's main screen holds the report owner and the directory, but "Create Expense Report" is still disabled with
"Not migrated yet". The expense rows are the core of the report, and every remaining capability (totals, submission,
chart) lives in the Create Expense Report dialog. So the dialog migrates next, with its line-item grid and its read-only
profile, and becomes reachable from the button, the File menu and, because browsers keep Ctrl+N and Ctrl+Shift+C, from a
Ctrl+K command bar (decision D3 in `docs/blazor-migration-loop.md`).

## What Changes

- The web app gets the Create Expense Report dialog as a modal overlay on the main screen (D1). It shows the report's
  email alias, employee number and cost center number in read-only fields, the expense grid, and Add Expense. Totals,
  OK/Cancel and the chart preview follow in their own changes; until OK/Cancel exist, Esc and the overlay's close button
  close the dialog.
- The grid lists the seed line items with the columns "Expense type", "Description" and "Cost" (right-aligned), no blank
  add row, in-place editing, Add Expense (selects the new row and focuses its first cell), Delete to remove the selected
  rows, and sort, reorder and resize on the columns. Sorting doesn't change the report's order.
- Cost uses the number rule without a length, as on the desktop: an invalid cost is marked invalid and not committed,
  and negative costs are still accepted (gap 6, carried over). The message is hidden, as for the profile fields (gap 7).
- "Create Expense Report" (button and File menu item) is enabled and opens the dialog.
- Ctrl+K opens a command bar with the command "Create Expense Report" (D3). Later changes add commands to it.
- **Retired scenario**: `application-shell` "Create is unavailable in the web app" described the web app only until the
  dialog was migrated. The requirement says so ("Until that dialog is available ..."). OpenSpec won't let a MODIFIED
  requirement drop a scenario, so the requirement "Create Expense Report command" is REMOVED and re-ADDED, host-neutral,
  as "Open the Create Expense Report dialog", with its two other scenario headings unchanged. The retired scenario was
  web-only, so no WPF test changes.
- The web coverage gate learns the rule the WPF gate already has: scenarios of a requirement that an open change
  REMOVES are no longer expected, so their test and rows go in the same change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `application-shell`: "Create Expense Report command" is replaced by "Open the Create Expense Report dialog",
  host-neutral (desktop shortcut vs. web command bar, desktop window vs. web overlay), without the "not migrated yet"
  sentence and its scenario. New requirement
  "Command bar" (web app only) with the scenarios "Open the command bar with Ctrl+K" and "Create Expense Report from the
  command bar". "Open the dialog with the keyboard shortcut" stays, desktop only.
- `expense-line-items`: "Remove a line item with the Delete key" and "Grid column interaction" lose their WPF DataGrid
  references and become host-neutral. No scenario heading changes.

`employee-profile` ("Read-only profile in the dialog") needs no delta: it holds for both apps as written.

## Impact

- **Web app**: `re-write/src/ExpenseIt.Web` gets `Components/CreateReport/` (dialog and its open command),
  `Components/LineItems/ExpenseGrid.razor`, and `Components/Commands/` (Ctrl+K command bar with a small JS key listener).
  `MigrationStatus.CreateExpenseReportDialog` becomes true.
- **Tests**: bUnit and Playwright tests for every web scenario of `expense-line-items`, the shell's dialog scenarios, the
  command bar, and "Profile values carried into the dialog". `re-write/scenario-coverage.md` gets the
  `expense-line-items` rows. "Sort by cost" stays `wpf-only` until the chart preview is migrated.
- **Coverage gates**: `re-write/tests/ExpenseIt.Web.Tests/SpecCoverageTests.cs` skips scenarios of REMOVED
  requirements, like the WPF gate. Both matrices drop the "Create is unavailable in the web app" row, and the web e2e
  test for it goes.
- **Dependencies**: none new.
- **WPF app**: no change. The WPF tests keep matching the unchanged scenario headings.
