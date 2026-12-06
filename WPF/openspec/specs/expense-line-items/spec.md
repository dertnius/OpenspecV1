# expense-line-items Specification

## Purpose
Defines the expense rows of a report: how they are listed, added, and edited in the Create Expense Report dialog. Baseline captured from `CreateExpenseReportDialogBox.*`, `LineItem.cs`, `LineItemCollection.cs`, and `App.xaml`.

## Requirements

### Requirement: Line item fields
Each line item SHALL have a type (text), a description (text), and a cost (whole number).

#### Scenario: Line item holds three fields
- **GIVEN** a line item with type "Meal", description "Mexican Lunch", and cost 12
- **WHEN** the line item is shown in the expense grid
- **THEN** the grid row shows "Meal", "Mexican Lunch", and "12"

### Requirement: Seed line items
On startup, the expense report SHALL contain these line items, in order: Meal / Mexican Lunch / 12, Meal / Italian Dinner / 45, Education / Developer Conference / 90, Travel / Taxi / 70, Travel / Hotel / 60.

#### Scenario: Initial grid contents
- **GIVEN** the application has just started
- **WHEN** the user opens the Create Expense Report dialog
- **THEN** the grid shows the five seed line items in the order listed

### Requirement: Expense grid
The dialog SHALL list all line items in a grid with the columns "Expense type", "Description", and "Cost". Cost SHALL be right-aligned. The grid SHALL NOT offer a built-in blank row for adding items.

#### Scenario: Grid columns
- **GIVEN** the Create Expense Report dialog is open
- **WHEN** the user looks at the expense grid
- **THEN** the column headers are "Expense type", "Description", and "Cost"
- **AND** no blank placeholder row is shown at the bottom

### Requirement: Add expense
The "Add Expense" button SHALL append a new line item with type "(Expense type)", description "(Description)", and cost 0. The system SHALL then select the new row and move keyboard focus to its first cell.

#### Scenario: Add a new expense row
- **GIVEN** the report has 5 line items
- **WHEN** the user clicks "Add Expense"
- **THEN** the report has 6 line items
- **AND** the last row shows "(Expense type)", "(Description)", and "0"
- **AND** the last row is selected with focus in its "Expense type" cell

### Requirement: Edit line items in place
The user SHALL be able to edit the type, description, and cost of any line item directly in the grid. Type and description SHALL accept any text, including empty text. A cost edit SHALL be committed only when it passes numeric validation (see `input-validation`).

#### Scenario: Edit a description
- **GIVEN** the dialog is open
- **WHEN** the user changes the description of "Taxi" to "Airport taxi"
- **THEN** the line item's description becomes "Airport taxi"

#### Scenario: Non-numeric cost is rejected
- **GIVEN** the dialog is open
- **WHEN** the user types `abc` in a Cost cell
- **THEN** the cell is marked invalid
- **AND** the line item's cost is not changed

### Requirement: Remove a line item with the Delete key
The expense grid SHALL remove the selected line items from the report when the user presses Delete while no cell is being edited (DataGrid default `CanUserDeleteRows`). No button or menu item SHALL be provided for removal.

#### Scenario: Delete a row
- **GIVEN** the dialog is open with 5 line items and the "Taxi" row is selected, not in edit mode
- **WHEN** the user presses Delete
- **THEN** the report has 4 line items and "Taxi" is no longer listed

### Requirement: Grid column interaction
The expense grid SHALL let the user sort by a column by clicking its header, reorder columns by dragging, and resize columns (DataGrid defaults). Sorting SHALL NOT change the order of line items in the report. Because the grid, the chart preview and chart windows share one sorted view of the line items, sorting the grid SHALL also reorder the chart's bars in the same way.

#### Scenario: Sort by cost
- **GIVEN** the dialog is open with the seed line items
- **WHEN** the user clicks the "Cost" column header
- **THEN** the grid rows are ordered by cost
- **AND** the chart preview shows the bars in the same cost order: Mexican Lunch, Italian Dinner, Hotel, Taxi, Developer Conference
- **AND** the report's line items keep their original order

