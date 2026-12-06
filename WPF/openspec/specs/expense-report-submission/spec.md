# expense-report-submission Specification

## Purpose
Defines how the user finishes the Create Expense Report dialog: accept with OK (blocked while there are validation errors) or close with Cancel. Baseline captured from `CreateExpenseReportDialogBox.*`. In the current behavior, nothing is saved or sent, and Cancel does not undo edits.

## Requirements

### Requirement: OK is blocked while there are errors
When the user presses OK and any cell in the expense grid has a validation error, the system SHALL show an error message box titled "Error" with the text "Please, fix the errors." and SHALL keep the dialog open.

#### Scenario: Submit with an invalid cost
- **GIVEN** a Cost cell holds the invalid value `abc`
- **WHEN** the user presses OK
- **THEN** an error message "Please, fix the errors." is shown
- **AND** after it is dismissed, the dialog is still open

### Requirement: OK accepts a valid report
When the user presses OK and the expense grid has no validation errors, the system SHALL show an information message box titled "ExpenseIt Standalone" with the text "Expense Report Created!" and SHALL close the dialog with a positive result.

#### Scenario: Submit a valid report
- **GIVEN** all expense cells are valid
- **WHEN** the user presses OK
- **THEN** the message "Expense Report Created!" is shown
- **AND** after it is dismissed, the dialog closes

### Requirement: OK is the default button
Pressing Enter in the dialog SHALL trigger OK when focus is on a control that does not handle Enter itself, such as a read-only text field. When another button has focus, Enter SHALL activate that button instead.

#### Scenario: Press Enter in a read-only field
- **GIVEN** the dialog is open and focus is on the Email Alias field
- **WHEN** the user presses Enter
- **THEN** the OK behavior runs

#### Scenario: Press Enter on Add Expense
- **GIVEN** the "Add Expense" button has focus
- **WHEN** the user presses Enter
- **THEN** a new line item is added and OK does not run

### Requirement: Cancel closes without undoing edits
Pressing Cancel or Esc SHALL close the dialog with a negative result. While a grid cell is being edited, the first Esc SHALL cancel the cell edit instead. Edits already made to the report SHALL remain, because the dialog edits the shared in-memory report directly.

#### Scenario: Cancel after adding an expense
- **GIVEN** the report has 5 line items
- **WHEN** the user clicks "Add Expense" and then presses Cancel
- **AND** the user opens the Create Expense Report dialog again
- **THEN** the report has 6 line items

### Requirement: Submission does not store or send data
Accepting a report SHALL NOT save, send, or reset the report data.

#### Scenario: Reopen after OK
- **GIVEN** the user accepted a report with OK
- **WHEN** the user opens the Create Expense Report dialog again
- **THEN** the same line items as before are shown
