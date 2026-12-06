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
| application-shell | Windows share one report | wpf-only | Needs the Create Expense Report dialog, which is not migrated yet. |
| application-shell | Data is not persisted | wpf-only | Desktop restart. The web app is covered by "Reloading the page restores the seed data". |
| application-shell | Reloading the page restores the seed data | manual | No migrated screen shows report data yet. Automated by migrate-employee-profile-to-blazor-web. |
| application-shell | Browser tabs have separate reports | manual | No migrated screen shows report data yet. Automated by migrate-employee-profile-to-blazor-web. |
| application-shell | Open the File menu | wpf-only | Desktop File menu with Exit. The web app is covered by "Open the File menu in the web app". |
| application-shell | Open the File menu in the web app | automated: e2e | |
| application-shell | Open the Help menu | automated: e2e | |
| application-shell | Open the dialog with the keyboard shortcut | wpf-only | The Create Expense Report dialog is not migrated yet. |
| application-shell | Open the dialog from the button | wpf-only | The Create Expense Report dialog is not migrated yet. |
| application-shell | Create is unavailable in the web app | automated: e2e | |
| application-shell | Exit the application | wpf-only | The web app has no Exit (see "No Exit in the web app"). |
| application-shell | No Exit in the web app | automated: e2e | |
| application-shell | Show the About box | automated: e2e | |
