# Web scenario coverage

The acceptance checklist of the Blazor rewrite. A capability is **migrated** once it has rows here, and from then on
`ExpenseIt.Web.Tests/SpecCoverageTests` checks every one of its scenarios (main spec plus open change deltas).

- `automated: unit` or `automated: e2e`: a `[Fact]` named `"<capability> / <Scenario>"` with that `Layer` trait covers it.
  Every e2e test saves a screenshot to `EVIDENCE_DIR` as evidence.
- `manual`: walk it by hand in the web app. The reason says why it isn't automated.
- `wpf-only`: the scenario describes the desktop app only, or a screen that is not migrated yet. The reason says which.

The WPF counterpart is `WPF/ExpenseItDemo.Tests/scenario-coverage.md`, where web-only scenarios are marked `web-only`.

| Capability | Scenario | Status | Reason |
|---|---|---|---|
| application-shell | Launch the application | wpf-only | Desktop window position and size. The web app is covered by "Open the web app". |
| application-shell | Open the web app | automated: e2e | |
| application-shell | Windows share one report | automated: e2e | |
| application-shell | Data is not persisted | wpf-only | Desktop restart. The web app is covered by "Reloading the page restores the seed data". |
| application-shell | Reloading the page restores the seed data | automated: e2e | |
| application-shell | Browser tabs have separate reports | automated: e2e | |
| application-shell | Open the File menu | wpf-only | Desktop File menu with Exit. The web app is covered by "Open the File menu in the web app". |
| application-shell | Open the File menu in the web app | automated: e2e | |
| application-shell | Open the Help menu | automated: e2e | |
| application-shell | Open the dialog with the keyboard shortcut | wpf-only | Desktop shortcut Ctrl+Shift+C, which opens DevTools in browsers. The web app uses the command bar (D3). |
| application-shell | Open the dialog from the button | automated: e2e | |
| application-shell | Open the command bar with Ctrl+K | automated: e2e | |
| application-shell | Create Expense Report from the command bar | automated: e2e | |
| application-shell | Exit the application | wpf-only | The web app has no Exit (see "No Exit in the web app"). |
| application-shell | No Exit in the web app | automated: e2e | |
| application-shell | Show the About box | automated: e2e | |
| employee-directory | Directory contents | automated: e2e | |
| employee-directory | Filter by CSG | automated: e2e | |
| employee-directory | Filter by Vendor | automated: e2e | |
| employee-directory | Initial filter | automated: e2e | |
| employee-directory | Arrow keys change the filter | automated: e2e | |
| employee-directory | Select an employee | automated: unit | |
| employee-profile | Initial profile values | automated: e2e | |
| employee-profile | Valid email updates the report | automated: unit | |
| employee-profile | Invalid email is not committed | automated: unit | |
| employee-profile | Five-digit number accepted | automated: unit | |
| employee-profile | Wrong length rejected | automated: unit | |
| employee-profile | Choose a cost center | automated: unit | |
| employee-profile | Hover over an invalid email | automated: e2e | |
| employee-profile | Profile values carried into the dialog | automated: e2e | |
| expense-line-items | Line item holds three fields | automated: unit | |
| expense-line-items | Initial grid contents | automated: e2e | |
| expense-line-items | Grid columns | automated: e2e | |
| expense-line-items | Add a new expense row | automated: e2e | |
| expense-line-items | Edit a description | automated: unit | |
| expense-line-items | Non-numeric cost is rejected | automated: unit | |
| expense-line-items | Delete a row | automated: unit | |
| expense-line-items | Sort by cost | wpf-only | Needs the chart preview, which is not migrated yet (migrate-expense-chart-to-blazor-web flips it). The grid sorts in the web app already. |
| input-validation | Single valid address | automated: unit | |
| input-validation | Address list | automated: unit | |
| input-validation | Surrounding text is accepted | automated: unit | |
| input-validation | Invalid address | automated: unit | |
| input-validation | Integer accepted | automated: unit | |
| input-validation | Negative integer accepted | automated: unit | |
| input-validation | Non-number rejected | automated: unit | |
| input-validation | Wrong length | automated: unit | |
| input-validation | Sign counts toward the length | automated: unit | |
| input-validation | Correct length | automated: unit | |
| input-validation | Employee number uses fixed length | automated: e2e | |
