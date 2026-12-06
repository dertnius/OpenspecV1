# expense-chart Specification

## Purpose
Defines the bar chart of a report's line items: a small preview inside the "View Chart" button and a full chart in a separate window. Baseline captured from `ViewChartWindow.*`, the `ExpenseChartBar` template in `App.xaml`, and the chart styles in `Styles.xaml`.

## Requirements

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

### Requirement: Chart preview button
The Create Expense Report dialog SHALL show a small version of the chart inside the "View Chart" button.

#### Scenario: Preview reflects new items
- **GIVEN** the dialog is open
- **WHEN** the user clicks "Add Expense"
- **THEN** the chart preview shows an additional bar

### Requirement: Chart window
Pressing "View Chart" SHALL open a new modeless chart window owned by the dialog, titled "ViewChartWindow" and sized 300x300. Each press SHALL open another window. The window SHALL show the chart, the total expenses, and a Close button that also responds to Esc. Chart windows SHALL close when the dialog closes.

#### Scenario: Open and close the chart window
- **GIVEN** the Create Expense Report dialog is open
- **WHEN** the user presses "View Chart"
- **THEN** a chart window opens showing the bars and "Total Expenses ($):"
- **AND** pressing Esc or Close closes the chart window

#### Scenario: Chart windows close with the dialog
- **GIVEN** a chart window is open
- **WHEN** the user closes the Create Expense Report dialog
- **THEN** the chart window closes too

### Requirement: Chart follows data changes
The chart SHALL update when line items are added or removed or when their costs or descriptions change.

#### Scenario: Cost change updates the bar
- **GIVEN** the chart window is open
- **WHEN** the user changes the cost of "Taxi" from 70 to 20 in the dialog
- **THEN** the "Taxi" bar becomes shorter and its label shows 20
