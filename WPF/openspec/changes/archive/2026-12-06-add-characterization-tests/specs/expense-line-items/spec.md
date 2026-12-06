## MODIFIED Requirements

### Requirement: Grid column interaction
The expense grid SHALL let the user sort by a column by clicking its header, reorder columns by dragging, and resize columns (DataGrid defaults). Sorting SHALL NOT change the order of line items in the report. Because the grid, the chart preview and chart windows share one sorted view of the line items, sorting the grid SHALL also reorder the chart's bars in the same way.

#### Scenario: Sort by cost
- **GIVEN** the dialog is open with the seed line items
- **WHEN** the user clicks the "Cost" column header
- **THEN** the grid rows are ordered by cost
- **AND** the chart preview shows the bars in the same cost order: Mexican Lunch, Italian Dinner, Hotel, Taxi, Developer Conference
- **AND** the report's line items keep their original order
