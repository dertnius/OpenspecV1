# expense-totals Specification

## Purpose
Defines how the report's total expense is calculated and kept up to date in the dialog and chart window. Baseline captured from `ExpenseReport.cs`, `LineItemCollection.cs`, and the "Total Expenses ($)" displays.

## Requirements

### Requirement: Total is the sum of costs
The report's total expense SHALL be the sum of the cost of all its line items.

#### Scenario: Total of seed data
- **GIVEN** the report holds the seed line items (12, 45, 90, 70, 60)
- **WHEN** the Create Expense Report dialog is opened
- **THEN** "Total Expenses ($):" shows 277

### Requirement: Total updates when a cost changes
When the cost of any line item changes, the system SHALL immediately refresh every displayed total.

#### Scenario: Edit a cost
- **GIVEN** the total is 277
- **WHEN** the user changes the cost of "Taxi" from 70 to 80 and commits the cell
- **THEN** the dialog shows a total of 287

#### Scenario: Chart window follows the change
- **GIVEN** the chart window is open showing a total of 277
- **WHEN** the user changes the cost of "Hotel" from 60 to 100 in the dialog
- **THEN** the chart window shows a total of 317

### Requirement: Removing an item does not refresh the total
When a line item is removed, the system SHALL NOT notify that the total changed. The displayed total SHALL keep its old value until a line item's cost changes or the window is reopened.

#### Scenario: Delete a row
- **GIVEN** the total is 277
- **WHEN** the user deletes the "Taxi" row (cost 70) with the Delete key
- **THEN** the dialog still shows a total of 277
- **AND** after the user changes any line item's cost, the total is recalculated without "Taxi"

### Requirement: Adding a zero-cost item keeps the total
Adding a new line item SHALL NOT change the total, because new items cost 0.

#### Scenario: Add an expense
- **GIVEN** the total is 277
- **WHEN** the user clicks "Add Expense"
- **THEN** the total is still 277
