# Design

## Context

Builds on `add-blazor-web-shell`: the main screen (`Home.razor`), the scoped `ExpenseReport`, the test harness and
the web coverage gate. In WPF, the profile is three bound controls in `MainWindow.xaml` with `EmailValidationRule` and
`NumberValidationRule` (fixed length 5) on the bindings, and the cost centers are an `XmlDataProvider` in `App.xaml`.
A WPF binding with a failing rule doesn't write the value back, so the report keeps its last valid value. MudBlazor
inputs have no such rule: whatever is bound is written.

## Goals / Non-Goals

**Goals:**
- Same commit rule, seed values, tooltips and error display as the desktop, including gap 7 (message hidden).
- Rules ported once and reused by later screens (the Cost column in the dialog).

**Non-Goals:**
- Fixing gap 7, the unanchored email pattern, or negative numbers. Each is its own change, for both apps.
- The dialog's read-only profile (`Profile values carried into the dialog`): it migrates with the dialog.
- `ui-accessibility` (access keys, the "Validation errors for assistive technology" requirement): migrates later.

## Decisions

### 1. A buffered field per input, committed only when valid

`EmployeeProfile.razor` keeps the text of each field in its own string. `Immediate="true"` raises the change on every
keystroke; the handler runs the rule, sets the field's error state, and writes to the report only when the rule passes.
Alternative: bind straight to the report and use MudBlazor's `Validation` func. Rejected because MudBlazor writes the
value before it validates, which would commit invalid values and break "Invalid email is not committed".

### 2. Error display: red outline, message only for assistive technology

The field gets `Error="true"` without `ErrorText`, so MudBlazor draws the red outline and no helper line. The message
goes into a hidden element referenced by the input's `aria-describedby`, which screen readers announce as the
accessible description. This is the web reading of the desktop's automation help text. Alternative: `ErrorText`.
Rejected for now because it would show the message on screen, which fixes gap 7 in one app only.

### 3. Tooltips wrap the fields

`MudTooltip` with the desktop texts ("Enter email.", "Enter employee number.", "Choose cost center."). The tooltip text
does not change with the error state.

### 4. Rules as plain C#

`Validation/EmailRule` and `Validation/NumberRule` return `null` when valid, or the desktop's message. The regex and the
`int.TryParse` call are copied as they are, so the two apps agree on every input.

### 5. Cost center selector

`MudSelect<string>` whose value is the cost center number and whose text is the name. The list is
`SeedData.CostCenters`, the four entries of `App.xaml`.

### 6. Test layers

| Scenario | Layer | Why |
|---|---|---|
| input-validation rule scenarios (10) | unit | Pure functions |
| Valid email updates the report, Invalid email is not committed, Five-digit number accepted, Wrong length rejected, Choose a cost center | unit (bUnit) | The outcome is the report's value, which no screen shows |
| Initial profile values, Hover over an invalid email, Employee number uses fixed length | e2e | What the user sees |
| application-shell: Reloading the page restores the seed data, Browser tabs have separate reports | e2e | Needs real circuits |
| Profile values carried into the dialog | wpf-only | The dialog is not migrated yet |

## Risks / Trade-offs

- [MudBlazor may not forward `aria-describedby` to the `<input>`] → The e2e test checks the input's accessible
  description, so a regression fails the build.
- [Hidden error text is poor UX] → Deliberate, to keep both apps alike. `show-validation-messages` fixes both.
- [The server culture decides `int.TryParse`] → Same as the desktop, which uses the current culture.

## Migration Plan

The web main screen gains the fields. The WPF app is unchanged. Rollback: revert the PR.
