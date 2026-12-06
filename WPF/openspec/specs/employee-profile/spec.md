# employee-profile Specification

## Purpose
Defines how the owner of the expense report is identified: email alias, employee number, and cost center. They are entered in the main window and shown read-only in the Create Expense Report dialog. Baseline captured from `MainWindow.xaml`, `CreateExpenseReportDialogBox.xaml`, `ExpenseReport.cs`, and `App.xaml`.

## Requirements

### Requirement: Seed profile data
On startup, the expense report SHALL hold the email alias `Someone@example.com`, employee number `57304`, and cost center `4032`.

#### Scenario: Initial profile values
- **GIVEN** the application has just started
- **WHEN** the main window is shown
- **THEN** the Email field shows `Someone@example.com`
- **AND** the Employee Number field shows `57304`
- **AND** the Cost Center selector shows "Sales"

### Requirement: Edit email alias
The main screen SHALL provide an Email text field bound two-way to the report's `Alias`. The report SHALL be updated on every keystroke, but only when the value passes email validation (see `input-validation`).

#### Scenario: Valid email updates the report
- **GIVEN** the main window is shown
- **WHEN** the user types `jane@contoso.com` into the Email field
- **THEN** the report's `Alias` becomes `jane@contoso.com`

#### Scenario: Invalid email is not committed
- **GIVEN** the report's `Alias` is `Someone@example.com`
- **WHEN** the user changes the Email field to `not-an-email`
- **THEN** the field is marked invalid with a red error outline
- **AND** the report's `Alias` keeps its last valid value

### Requirement: Edit employee number
The main screen SHALL provide an Employee Number text field bound two-way to the report's `EmployeeNumber`. The report SHALL be updated on every keystroke, but only when the value passes the number rule with a fixed length of 5 (see `input-validation`).

#### Scenario: Five-digit number accepted
- **GIVEN** the main window is shown
- **WHEN** the user enters `12345` in the Employee Number field
- **THEN** the report's `EmployeeNumber` becomes `12345`

#### Scenario: Wrong length rejected
- **GIVEN** the main window is shown
- **WHEN** the user enters `123` in the Employee Number field
- **THEN** the field is marked invalid with a red error outline
- **AND** the message "Number must be 5 digits long." is exposed to assistive technology as the field's help text (automation help text on the desktop, accessible description in the web app)
- **AND** the report's `EmployeeNumber` is not changed

### Requirement: Select cost center
The main window SHALL provide a Cost Center drop-down listing the cost centers Sales (4032), Marketing (4034), Human Resources (5061), and Research and Development (5062), shown by name. The selected cost center number SHALL be stored in the report's `CostCenter`.

#### Scenario: Choose a cost center
- **GIVEN** the main window is shown
- **WHEN** the user selects "Marketing" in the Cost Center drop-down
- **THEN** the report's `CostCenter` becomes `4034`

### Requirement: Validation error display
When a profile field fails validation, the field SHALL be marked invalid with a red error outline. The error message SHALL NOT be shown on screen: it SHALL be exposed only to assistive technology, as the field's automation help text on the desktop and as its accessible description in the web app. The field's tooltip SHALL keep showing its normal hint text.

#### Scenario: Hover over an invalid email
- **GIVEN** the Email field holds the invalid value `jane.doe`
- **WHEN** the user hovers over the Email field
- **THEN** the tooltip shows "Enter email." and not the validation message

### Requirement: Read-only profile in the dialog
The Create Expense Report dialog SHALL show the email alias, employee number, and cost center number of the report in read-only fields.

#### Scenario: Profile values carried into the dialog
- **GIVEN** the user set the Email to `jane@contoso.com` and the Cost Center to Marketing in the main window
- **WHEN** the user opens the Create Expense Report dialog
- **THEN** the Email Alias field shows `jane@contoso.com`
- **AND** the Cost Center field shows `4034`
- **AND** these fields cannot be edited
