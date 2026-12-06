# Web scenario coverage report

Migrated scenarios: 49. Automated: 43 (20 unit, 23 e2e). Manual: 0. WPF only: 6.

| Capability | Automated | Manual | WPF only | Total |
|---|---|---|---|---|
| application-shell | 11 | 0 | 5 | 16 |
| employee-directory | 6 | 0 | 0 | 6 |
| employee-profile | 8 | 0 | 0 | 8 |
| expense-line-items | 7 | 0 | 1 | 8 |
| input-validation | 11 | 0 | 0 | 11 |

| Scenario | Status |
|---|---|
| application-shell / Launch the application | wpf-only: Desktop window position and size. The web app is covered by "Open the web app". |
| application-shell / Open the web app | automated: e2e |
| application-shell / Windows share one report | automated: e2e |
| application-shell / Data is not persisted | wpf-only: Desktop restart. The web app is covered by "Reloading the page restores the seed data". |
| application-shell / Reloading the page restores the seed data | automated: e2e |
| application-shell / Browser tabs have separate reports | automated: e2e |
| application-shell / Open the File menu | wpf-only: Desktop File menu with Exit. The web app is covered by "Open the File menu in the web app". |
| application-shell / Open the File menu in the web app | automated: e2e |
| application-shell / Open the Help menu | automated: e2e |
| application-shell / Exit the application | wpf-only: The web app has no Exit (see "No Exit in the web app"). |
| application-shell / No Exit in the web app | automated: e2e |
| application-shell / Show the About box | automated: e2e |
| employee-directory / Directory contents | automated: e2e |
| employee-directory / Filter by CSG | automated: e2e |
| employee-directory / Filter by Vendor | automated: e2e |
| employee-directory / Initial filter | automated: e2e |
| employee-directory / Arrow keys change the filter | automated: e2e |
| employee-directory / Select an employee | automated: unit |
| employee-profile / Initial profile values | automated: e2e |
| employee-profile / Valid email updates the report | automated: unit |
| employee-profile / Invalid email is not committed | automated: unit |
| employee-profile / Five-digit number accepted | automated: unit |
| employee-profile / Wrong length rejected | automated: unit |
| employee-profile / Choose a cost center | automated: unit |
| employee-profile / Hover over an invalid email | automated: e2e |
| employee-profile / Profile values carried into the dialog | automated: e2e |
| expense-line-items / Line item holds three fields | automated: unit |
| expense-line-items / Initial grid contents | automated: e2e |
| expense-line-items / Grid columns | automated: e2e |
| expense-line-items / Add a new expense row | automated: e2e |
| expense-line-items / Edit a description | automated: unit |
| expense-line-items / Non-numeric cost is rejected | automated: unit |
| expense-line-items / Delete a row | automated: unit |
| expense-line-items / Sort by cost | wpf-only: Needs the chart preview, which is not migrated yet (migrate-expense-chart-to-blazor-web flips it). The grid sorts in the web app already. |
| input-validation / Single valid address | automated: unit |
| input-validation / Address list | automated: unit |
| input-validation / Surrounding text is accepted | automated: unit |
| input-validation / Invalid address | automated: unit |
| input-validation / Integer accepted | automated: unit |
| input-validation / Negative integer accepted | automated: unit |
| input-validation / Non-number rejected | automated: unit |
| input-validation / Wrong length | automated: unit |
| input-validation / Sign counts toward the length | automated: unit |
| input-validation / Correct length | automated: unit |
| input-validation / Employee number uses fixed length | automated: e2e |
| application-shell / Open the dialog with the keyboard shortcut | wpf-only: Desktop shortcut Ctrl+Shift+C, which opens DevTools in browsers. The web app uses the command bar (D3). |
| application-shell / Open the dialog from the button | automated: e2e |
| application-shell / Open the command bar with Ctrl+K | automated: e2e |
| application-shell / Create Expense Report from the command bar | automated: e2e |
