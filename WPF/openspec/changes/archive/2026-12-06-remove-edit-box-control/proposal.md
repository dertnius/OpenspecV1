# Proposal

## Why

`EditBoxControlLibrary` is referenced by the app but never used, and on its own it renders nothing (empty
`Themes/Generic.xaml`). Its spec, 10 tests and project reference describe code no user can reach. Porting it to Blazor
would rebuild dead code, and MudBlazor's data grid already edits cells in place. The user chose to remove it
(2026-12-06), which settles gaps 1 and 11 in `WPF/system.md`.

## What Changes

- **BREAKING** (for code only, not for users): delete `WPF/EditBoxControlLibrary/` and the project references to it
  from `ExpenseItDemo` and `ExpenseItDemo.Tests`.
- Remove the `edit-box-control` spec: all 5 requirements are REMOVED and the change sets `retire_capabilities: true`,
  so archiving deletes the spec.
- Remove `EditBoxControlTests` (10 tests) and its 10 rows in `scenario-coverage.md`, and the library's entry in
  `coverage.runsettings`.
- Update `WPF/system.md` (capability map, gaps 1 and 11) and `AGENTS.md` (layout, "Ask first").

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `edit-box-control`: retired. All requirements removed.

## Impact

- **Users**: none. The control never appeared in the app.
- **Code**: one library project deleted, two project references removed. No production code of the app changes.
- **Tests**: WPF tests drop from 68 to 58; the WPF coverage gate drops 10 scenarios.
- **Migration**: one capability fewer for the Blazor rewrite. `docs/blazor-migration-loop.md` drops its row on its
  branch (it lives on the open migration stack, so that edit lands there).
- **Approval**: deleting files and removing the library are "Ask first" in `AGENTS.md`. The user approved Option A on
  2026-12-06. Copy this note into the PR description.
