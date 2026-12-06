# Scenario coverage

Every `#### Scenario:` in `openspec/specs/` has one row here. `SpecCoverageTests` fails when this table, the specs
and the tests disagree.

- `automated: model` or `automated: window`: a `[Fact]` named `"<capability> / <Scenario>"` covers it.
- `manual`: walk it by hand. The reason says why it can't run headless.
- `web-only`: the scenario describes only the Blazor app. It is tested in `re-write/` (see `re-write/scenario-coverage.md`, the web app's acceptance checklist).

| Capability | Scenario | Status | Reason |
|---|---|---|---|
| application-shell | Launch the application | automated: window | |
| application-shell | Open the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Windows share one report | automated: window | |
| application-shell | Data is not persisted | manual | Needs the app to be closed and started again. |
| application-shell | Reloading the page restores the seed data | web-only | Web app only. Tested in re-write/. |
| application-shell | Browser tabs have separate reports | web-only | Web app only. Tested in re-write/. |
| application-shell | Open the File menu | automated: window | |
| application-shell | Open the File menu in the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Open the Help menu | automated: window | |
| application-shell | Open the dialog with the keyboard shortcut | automated: window | |
| application-shell | Open the dialog from the button | automated: window | |
| application-shell | Create is unavailable in the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Exit the application | automated: window | |
| application-shell | No Exit in the web app | web-only | Web app only. Tested in re-write/. |
| application-shell | Show the About box | manual | Shows a blocking MessageBox. |
| edit-box-control | Initial state | automated: window | |
| edit-box-control | Editing state set directly | automated: window | |
| edit-box-control | EditBox used without a template | automated: window | |
| edit-box-control | Template supplies the text part | automated: window | |
| edit-box-control | Click on a selected row | automated: window | |
| edit-box-control | First click selects, second click edits | automated: window | |
| edit-box-control | Right click is ignored | automated: window | |
| edit-box-control | Commit with Enter | automated: window | |
| edit-box-control | Focus leaves the editor | automated: window | |
| edit-box-control | Mouse wheel over the list | automated: window | |
| employee-directory | Directory contents | automated: window | |
| employee-directory | Filter by CSG | automated: window | |
| employee-directory | Filter by Vendor | automated: window | |
| employee-directory | Initial filter | automated: window | |
| employee-directory | Arrow keys change the filter | manual | Arrow-key focus moves need a shown, focused window. The focus-to-filter half is automated by Filter by CSG and Filter by Vendor. |
| employee-directory | Select an employee | automated: window | |
| employee-profile | Initial profile values | automated: window | |
| employee-profile | Valid email updates the report | automated: window | |
| employee-profile | Invalid email is not committed | automated: window | |
| employee-profile | Five-digit number accepted | automated: window | |
| employee-profile | Wrong length rejected | automated: window | |
| employee-profile | Choose a cost center | automated: window | |
| employee-profile | Hover over an invalid email | automated: window | |
| employee-profile | Profile values carried into the dialog | automated: window | |
| expense-chart | Chart follows the grid's sort order | automated: window | |
| expense-chart | Chart of the seed data | automated: window | |
| expense-chart | Preview reflects new items | automated: window | |
| expense-chart | Open and close the chart window | automated: window | |
| expense-chart | Chart windows close with the dialog | manual | Needs a shown chart window owned by a modal dialog. |
| expense-chart | Cost change updates the bar | automated: window | |
| expense-line-items | Line item holds three fields | automated: window | |
| expense-line-items | Initial grid contents | automated: window | |
| expense-line-items | Grid columns | automated: window | |
| expense-line-items | Add a new expense row | automated: window | |
| expense-line-items | Edit a description | automated: window | |
| expense-line-items | Non-numeric cost is rejected | automated: window | |
| expense-line-items | Delete a row | automated: window | |
| expense-line-items | Sort by cost | automated: window | |
| expense-report-submission | Submit with an invalid cost | manual | OK shows a blocking MessageBox. |
| expense-report-submission | Submit a valid report | manual | OK shows a blocking MessageBox and sets DialogResult, which needs ShowDialog. |
| expense-report-submission | Press Enter in a read-only field | manual | Needs real keyboard focus in a modal dialog, and OK shows a MessageBox. |
| expense-report-submission | Press Enter on Add Expense | manual | Needs real keyboard focus in a modal dialog. |
| expense-report-submission | Cancel after adding an expense | automated: window | |
| expense-report-submission | Reopen after OK | manual | OK shows a blocking MessageBox and sets DialogResult, which needs ShowDialog. |
| expense-totals | Total of seed data | automated: window | |
| expense-totals | Edit a cost | automated: window | |
| expense-totals | Chart window follows the change | automated: window | |
| expense-totals | Delete a row | automated: window | |
| expense-totals | Add an expense | automated: window | |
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
| input-validation | Employee number uses fixed length | automated: window | |
| ui-accessibility | Screen reader reads the email field | automated: window | |
| ui-accessibility | Cost center items are named | automated: window | |
| ui-accessibility | Invalid employee number | automated: window | |
| ui-accessibility | Open the File menu with the keyboard | manual | Access keys need a shown, focused window. |
| ui-accessibility | Jump to the employee number | manual | Access keys and keyboard focus need a shown window. |
| ui-accessibility | Add an expense with the keyboard | manual | Access key in a dialog that only opens modally. |
| ui-accessibility | Press Alt+C in the dialog | manual | Duplicate access key and focus in a modal dialog. |
| ui-accessibility | Hover over the create button | automated: window | |
| ui-accessibility | Wrap around the radio group | manual | Arrow-key focus cycling needs a shown window. |
| ui-accessibility | Focus in high contrast | manual | Needs Windows high-contrast mode and rendering. |
| ui-accessibility | Grid in high contrast | manual | Needs Windows high-contrast mode and a modal dialog. |
