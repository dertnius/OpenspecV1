# Scenario coverage

Every `#### Scenario:` in `openspec/specs/` has one row here. `SpecCoverageTests` fails when this table, the specs
and the tests disagree.

- `automated: model` or `automated: window`: a `[Fact]` named `"<capability> / <Scenario>"` covers it.
- `automated: ui`: a test with that name in `WPF/ExpenseItDemo.UiTests` drives the real app with FlaUI and saves
  screenshots of it to the WPF baseline. A scenario tested in both projects lists both layers: `automated: window, ui`.
- `manual`: walk it by hand. The reason says why it can't run headless.
- `web-only`: the scenario describes only the Blazor app. It is tested in `re-write/` (see `re-write/scenario-coverage.md`, the web app's acceptance checklist).

| Capability | Scenario | Status | Reason |
|---|---|---|---|
| application-shell | Launch the application | automated: window, ui | |
| application-shell | Open the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Windows share one report | automated: window, ui | |
| application-shell | Data is not persisted | automated: ui | |
| application-shell | Reloading the page restores the seed data | web-only | Web app only. Tested in re-write/. |
| application-shell | Browser tabs have separate reports | web-only | Web app only. Tested in re-write/. |
| application-shell | Open the File menu | automated: window, ui | |
| application-shell | Open the File menu in the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Open the Help menu | automated: window, ui | |
| application-shell | Open the dialog with the keyboard shortcut | automated: window, ui | |
| application-shell | Open the dialog from the button | automated: window, ui | |
| application-shell | Open the command bar with Ctrl+K | web-only | Web app only. Tested in re-write/. |
| application-shell | Create Expense Report from the command bar | web-only | Web app only. Tested in re-write/. |
| application-shell | Exit the application | automated: window, ui | |
| application-shell | No Exit in the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Show the About box | automated: ui | |
| employee-directory | Directory contents | automated: window, ui | |
| employee-directory | Filter by CSG | automated: window, ui | |
| employee-directory | Filter by Vendor | automated: window, ui | |
| employee-directory | Initial filter | automated: window, ui | |
| employee-directory | Arrow keys change the filter | automated: ui | |
| employee-directory | Select an employee | automated: window, ui | |
| employee-profile | Initial profile values | automated: window, ui | |
| employee-profile | Valid email updates the report | automated: window, ui | |
| employee-profile | Invalid email is not committed | automated: window, ui | |
| employee-profile | Five-digit number accepted | automated: window, ui | |
| employee-profile | Wrong length rejected | automated: window, ui | |
| employee-profile | Choose a cost center | automated: window, ui | |
| employee-profile | Hover over an invalid email | automated: window, ui | |
| employee-profile | Profile values carried into the dialog | automated: window, ui | |
| expense-chart | Chart follows the grid's sort order | automated: window, ui | |
| expense-chart | Chart of the seed data | automated: window, ui | |
| expense-chart | Preview reflects new items | automated: window, ui | |
| expense-chart | Open and close the chart window | automated: window, ui | |
| expense-chart | Chart windows close with the dialog | automated: ui | |
| expense-chart | Cost change updates the bar | automated: window, ui | |
| expense-line-items | Line item holds three fields | automated: window, ui | |
| expense-line-items | Initial grid contents | automated: window, ui | |
| expense-line-items | Grid columns | automated: window, ui | |
| expense-line-items | Add a new expense row | automated: window, ui | |
| expense-line-items | Edit a description | automated: window, ui | |
| expense-line-items | Non-numeric cost is rejected | automated: window, ui | |
| expense-line-items | Delete a row | automated: window, ui | |
| expense-line-items | Sort by cost | automated: window, ui | |
| expense-report-submission | Submit with an invalid cost | automated: ui | |
| expense-report-submission | Submit a valid report | automated: ui | |
| expense-report-submission | Press Enter in a read-only field | automated: ui | |
| expense-report-submission | Press Enter on Add Expense | automated: ui | |
| expense-report-submission | Cancel after adding an expense | automated: window, ui | |
| expense-report-submission | Reopen after OK | automated: ui | |
| expense-totals | Total of seed data | automated: window, ui | |
| expense-totals | Edit a cost | automated: window, ui | |
| expense-totals | Chart window follows the change | automated: window, ui | |
| expense-totals | Delete a row | automated: window, ui | |
| expense-totals | Add an expense | automated: window, ui | |
| input-validation | Single valid address | automated: model | |
| input-validation | Address list | automated: model | |
| input-validation | Surrounding text is accepted | automated: model | |
| input-validation | Invalid address | automated: model | |
| input-validation | Integer accepted | automated: model | |
| input-validation | Negative integer accepted | automated: model | |
| input-validation | Non-number rejected | automated: model | |
| input-validation | Wrong length | automated: model | |
| input-validation | Sign counts toward the length | automated: model | |
| input-validation | Correct length | automated: model | |
| input-validation | Employee number uses fixed length | automated: window, ui | |
| ui-accessibility | Screen reader reads the email field | automated: window, ui | |
| ui-accessibility | Cost center items are named | automated: window, ui | |
| ui-accessibility | Invalid employee number | automated: window, ui | |
| ui-accessibility | Open the File menu with the keyboard | automated: ui | |
| ui-accessibility | Jump to the employee number | automated: ui | |
| ui-accessibility | Add an expense with the keyboard | automated: ui | |
| ui-accessibility | Press Alt+C in the dialog | automated: ui | |
| ui-accessibility | Hover over the create button | automated: window, ui | |
| ui-accessibility | Wrap around the radio group | automated: ui | |
| ui-accessibility | Focus in high contrast | manual | Needs Windows high-contrast mode and rendering. |
| ui-accessibility | Grid in high contrast | manual | Needs Windows high-contrast mode and a modal dialog. |
