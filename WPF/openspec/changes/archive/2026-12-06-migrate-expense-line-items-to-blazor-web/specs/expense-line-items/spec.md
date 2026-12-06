## MODIFIED Requirements

### Requirement: Remove a line item with the Delete key
The expense grid SHALL remove the selected line items from the report when the user presses Delete while no cell is being edited. No button or menu item SHALL be provided for removal.

#### Scenario: Delete a row
- **GIVEN** the dialog is open with 5 line items and the "Taxi" row is selected, not in edit mode
- **WHEN** the user presses Delete
- **THEN** the report has 4 line items and "Taxi" is no longer listed

### Requirement: Grid column interaction
The expense grid SHALL let the user sort by a column by clicking its header, reorder columns by dragging, and resize columns. Sorting SHALL NOT change the order of line items in the report. Because the grid, the chart preview and chart windows share one sorted view of the line items, sorting the grid SHALL also reorder the chart's bars in the same way.

#### Scenario: Sort by cost
- **GIVEN** the dialog is open with the seed line items
- **WHEN** the user clicks the "Cost" column header
- **THEN** the grid rows are ordered by cost
- **AND** the chart preview shows the bars in the same cost order: Mexican Lunch, Italian Dinner, Hotel, Taxi, Developer Conference
- **AND** the report's line items keep their original order
