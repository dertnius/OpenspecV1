# Proposal

## Why

The last part of the desktop main window that the web app lacks is the employee directory: the FTE / CSG / Vendor
filter and the list of employees. It depends only on seed data, so it completes the entry screen.

## What Changes

- The web app's main screen shows the employee types FTE, CSG and Vendor as a radio group, FTE selected at start, and
  the list of employees of the selected type, with the desktop's tooltips.
- Arrow keys move between the types and select them, as on the desktop.
- Selecting an employee highlights it and changes nothing else (gap 4 in `WPF/system.md`, carried over).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. Every `employee-directory` requirement describes behavior a browser radio group and list already have:
one type at a time, a filtered list, FTE at start, arrow keys that move focus and check the type they land on, and a
selection that doesn't touch the report. The change sets `skip_specs: true`.

## Impact

- **Web app**: `Data/SeedData.Employees` and an `EmployeeDirectory` component on the main screen.
- **Tests**: Playwright tests for the five visible scenarios (including "Arrow keys change the filter", which is manual
  on the desktop) and a bUnit test for "Select an employee". `re-write/scenario-coverage.md` gets the
  `employee-directory` rows.
- **Dependencies**: none new. **WPF**: no change.
