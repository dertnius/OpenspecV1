# Design

## Context

Builds on the main screen of `add-blazor-web-shell` and `migrate-employee-profile-to-blazor-web`. On the desktop the
directory is an `XmlDataProvider` filtered by XPath when a radio button gets keyboard focus, and a `ListBox` whose
selection is bound to nothing.

## Goals / Non-Goals

**Goals:**
- The same filter, start state, keyboard behavior and display-only selection as the desktop.

**Non-Goals:**
- Making the selection fill the profile (gap 4). That is its own change, for both apps.
- `ui-accessibility` ("Radio group keyboard navigation", wrap-around). The browser gives a native radio group the same
  single Tab stop and wrap-around, but the scenario is checked when `ui-accessibility` migrates.

## Decisions

### 1. `MudRadioGroup` with native radios

`MudRadioGroup<string>` renders native `<input type="radio">` elements with one shared name, so the browser makes the
group a single Tab stop and arrow keys move focus and check the option they land on. That is exactly "Filter follows
keyboard focus". The filter runs when the group's value changes. Alternative: a `MudToggleGroup` or chips. Rejected
because they are buttons, with no arrow-key selection.

### 2. A plain list, selection kept in the component

`MudList<Employee>` with single selection. The selected employee is component state only, so the report never sees
it. The list shows names only, like the desktop.

### 3. Seed data as C#

`SeedData.Employees` holds the five `App.xaml` employees with name, type and employee number.

### 4. Test layers

| Scenario | Layer |
|---|---|
| Directory contents, Filter by CSG, Filter by Vendor, Initial filter, Arrow keys change the filter | e2e |
| Select an employee | unit (bUnit): the outcome is the report's employee number, which no screen shows |

## Risks / Trade-offs

- [A future MudBlazor version could render custom radios without native inputs] → "Arrow keys change the filter"
  is an e2e test, so the build fails if arrow keys stop selecting.

## Migration Plan

The web main screen gains the directory. The WPF app is unchanged. Rollback: revert the PR.
