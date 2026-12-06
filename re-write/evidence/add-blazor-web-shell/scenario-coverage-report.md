# Web scenario coverage report

Migrated scenarios: 15. Automated: 6 (0 unit, 6 e2e). Manual: 2. WPF only: 7.

| Capability | Automated | Manual | WPF only | Total |
|---|---|---|---|---|
| application-shell | 6 | 2 | 7 | 15 |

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
| application-shell / Open the web app | automated: e2e |
| application-shell / Reloading the page restores the seed data | manual: No migrated screen shows report data yet. Automated by migrate-employee-profile-to-blazor-web. |
| application-shell / Browser tabs have separate reports | manual: No migrated screen shows report data yet. Automated by migrate-employee-profile-to-blazor-web. |
| application-shell / Open the File menu in the web app | automated: e2e |
| application-shell / Create is unavailable in the web app | automated: e2e |
| application-shell / No Exit in the web app | automated: e2e |
