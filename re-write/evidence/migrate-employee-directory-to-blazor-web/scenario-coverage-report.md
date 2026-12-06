# Web scenario coverage report

Migrated scenarios: 40. Automated: 32 (16 unit, 16 e2e). Manual: 0. WPF only: 8.

| Capability | Automated | Manual | WPF only | Total |
|---|---|---|---|---|
| application-shell | 8 | 0 | 7 | 15 |
| employee-directory | 6 | 0 | 0 | 6 |
| employee-profile | 7 | 0 | 1 | 8 |
| input-validation | 11 | 0 | 0 | 11 |

| Scenario | Status |
|---|---|
| application-shell / Launch the application | wpf-only: Desktop window position and size. The web app is covered by "Open the web app". |
| application-shell / Windows share one report | wpf-only: Needs the Create Expense Report dialog, which is not migrated yet. |
| application-shell / Data is not persisted | wpf-only: Desktop restart. The web app is covered by "Reloading the page restores the seed data". |
| application-shell / Open the File menu | wpf-only: Desktop File menu with Exit. The web app is covered by "Open the File menu in the web app". |
| application-shell / Open the Help menu | automated: e2e |
| application-shell / Open the dialog with the keyboard shortcut | wpf-only: The Create Expense Report dialog is not migrated yet. |
| application-shell / Open the dialog from the button | wpf-only: The Create Expense Report dialog is not migrated yet. |
| application-shell / Exit the application | wpf-only: The web app has no Exit (see "No Exit in the web app"). |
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
| employee-profile / Profile values carried into the dialog | wpf-only: The Create Expense Report dialog is not migrated yet. |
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
| application-shell / Open the web app | automated: e2e |
| application-shell / Reloading the page restores the seed data | automated: e2e |
| application-shell / Browser tabs have separate reports | automated: e2e |
| application-shell / Open the File menu in the web app | automated: e2e |
| application-shell / Create is unavailable in the web app | automated: e2e |
| application-shell / No Exit in the web app | automated: e2e |
