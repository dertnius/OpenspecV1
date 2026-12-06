# Tasks

## 1. The dialog and how it opens

- [x] 1.1 Add `CreateExpenseReportDialog` (read-only Email Alias, Employee Number, Cost Center; Add Expense) and the scoped `CreateExpenseReportCommand`; set `MigrationStatus.CreateExpenseReportDialog` to true and wire the button and the File menu item. Verify with e2e tests "Open the dialog from the button", "Windows share one report" and "Profile values carried into the dialog"

## 2. Expense grid

- [x] 2.1 Add `ExpenseGrid` (MudDataGrid, columns "Expense type", "Description", right-aligned "Cost", no add row, single sort, column drag and resize). Verify with "Line item holds three fields" (unit), "Initial grid contents" and "Grid columns" (e2e)
- [x] 2.2 Cell editing with the buffered cost rule, row selection and Delete. Verify with unit tests "Edit a description", "Non-numeric cost is rejected" and "Delete a row"
- [x] 2.3 Add Expense appends, selects and focuses the new row's first cell. Verify with e2e test "Add a new expense row"

## 3. Command bar

- [x] 3.1 Add `CommandBar` (Ctrl+K listener) and `CommandBarDialog` in `MainLayout` with the command "Create Expense Report". Verify with e2e tests "Open the command bar with Ctrl+K" and "Create Expense Report from the command bar"

## 4. Coverage

- [x] 4.1 Web gate: skip scenarios of REMOVED requirements in open changes, like the WPF gate. Remove the e2e test and both matrix rows of "Create is unavailable in the web app"
- [x] 4.2 Add the `expense-line-items` rows to `re-write/scenario-coverage.md` ("Sort by cost" is `wpf-only`), flip the dialog rows of `application-shell` and `employee-profile` to automated, add the command bar rows, and add `web-only` rows for the new web scenarios to `WPF/ExpenseItDemo.Tests/scenario-coverage.md`. Update the capability order in `docs/blazor-migration-loop.md`. Verify that both coverage gates pass

## 5. Integration check

- [x] 5.1 Run the five gates from `docs/blazor-migration-loop.md` with `EVIDENCE_DIR=re-write/evidence/migrate-expense-line-items-to-blazor-web`. Verify that all pass and one screenshot exists per e2e test

## Workflow follow-up

- Open a PR from `migrate-expense-line-items-to-blazor-web` into `blazor-rewrite`, with the evidence.
- After merge, archive with `/openspec-archive-change migrate-expense-line-items-to-blazor-web`.
