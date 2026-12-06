## MODIFIED Requirements

### Requirement: One bar per line item
The chart SHALL show one bar per line item, in the order the expense grid currently shows them: line item order, unless the grid is sorted (see `expense-line-items`). Each bar's height SHALL be set to the item's cost in device-independent pixels before the whole chart is scaled uniformly to fit its area, so bar heights are proportional to cost. Each bar SHALL be labeled with the item's description and cost.

#### Scenario: Chart of the seed data
- **GIVEN** the report holds the five seed line items
- **WHEN** the chart is shown
- **THEN** five bars are shown, labeled "Mexican Lunch", "Italian Dinner", "Developer Conference", "Taxi", and "Hotel"
- **AND** the "Developer Conference" bar (cost 90) is the tallest

#### Scenario: Chart follows the grid's sort order
- **GIVEN** the user sorted the expense grid by cost
- **WHEN** a chart window is opened
- **THEN** its bars are in cost order: Mexican Lunch, Italian Dinner, Hotel, Taxi, Developer Conference
