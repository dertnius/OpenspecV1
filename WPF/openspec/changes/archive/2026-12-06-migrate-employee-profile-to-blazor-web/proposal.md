# Proposal

## Why

The main screen of the web app has a menu and a button but no report owner yet. The profile fields (Email, Employee
Number, Cost Center) are the first thing users fill in, and they depend only on the shell's per-session report and on
the email and number rules. So they migrate next, together with those rules.

## What Changes

- The web app's main screen shows Email, Employee Number and Cost Center, with the seed values, the same tooltips, and
  the same commit rule as the desktop: the report takes a value on every keystroke, but only when it is valid.
- An invalid field gets a red error outline. As on the desktop, the message is **not** shown on screen; it is exposed
  only to assistive technology, now as the field's accessible description (gap 7 in `WPF/system.md` is carried over,
  not fixed).
- The email rule and the number rule (with and without a fixed length) are ported to the web app unchanged.
- The two `application-shell` web scenarios that needed a field showing report data ("Reloading the page restores the
  seed data", "Browser tabs have separate reports") become automated.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `employee-profile`: "Edit email alias", "Edit employee number" and "Validation error display" become host-neutral.
  The desktop's "default WPF error border" and "automation help text" become a red error outline and a message exposed
  only to assistive technology (automation help text on the desktop, accessible description in the web app). The main
  window becomes the main screen. No scenario heading changes.

`input-validation` is migrated without a delta: its rules describe behavior only and hold for both apps.

## Impact

- **Web app**: `re-write/src/ExpenseIt.Web` gets `Validation/` (the two rules), `Data/SeedData.CostCenters`, and an
  `EmployeeProfile` component on the main screen.
- **Tests**: bUnit tests for the rule scenarios and the commit rule, Playwright tests for what the user sees.
  `re-write/scenario-coverage.md` gets the `employee-profile` and `input-validation` rows.
- **Dependencies**: none new.
- **WPF**: no change. The WPF tests keep matching the unchanged scenario headings.
