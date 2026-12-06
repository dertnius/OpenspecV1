## MODIFIED Requirements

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

### Requirement: Validation error display
When a profile field fails validation, the field SHALL be marked invalid with a red error outline. The error message SHALL NOT be shown on screen: it SHALL be exposed only to assistive technology, as the field's automation help text on the desktop and as its accessible description in the web app. The field's tooltip SHALL keep showing its normal hint text.

#### Scenario: Hover over an invalid email
- **GIVEN** the Email field holds the invalid value `jane.doe`
- **WHEN** the user hovers over the Email field
- **THEN** the tooltip shows "Enter email." and not the validation message
