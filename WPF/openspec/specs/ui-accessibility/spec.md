# ui-accessibility Specification

## Purpose
Defines the accessibility behavior shared by all windows: automation names for assistive technology, access keys, tooltips, keyboard navigation, and high-contrast support. Baseline captured from the `.xaml` files and `Styles.xaml`.

## Requirements

### Requirement: Automation names
Every input, list, grid, and chart SHALL expose an automation name: Email, Employee Number, Cost Center, Employee Name, Expense Report, Email Alias, View Chart, and Expenses Chart. Each cost center item and each employee list item SHALL expose its name.

#### Scenario: Screen reader reads the email field
- **GIVEN** a screen reader is running
- **WHEN** focus moves to the email text box in the main window
- **THEN** the screen reader announces "Email"

#### Scenario: Cost center items are named
- **GIVEN** a screen reader is running
- **WHEN** the user moves through the Cost Center drop-down items
- **THEN** each item is announced by its cost center name, such as "Marketing"

### Requirement: Validation errors for assistive technology
When a main-window input fails validation, its validation message SHALL be exposed as the field's automation help text.

#### Scenario: Invalid employee number
- **GIVEN** a screen reader is running
- **WHEN** the Employee Number field holds `123`
- **THEN** the field's help text is "Number must be 5 digits long."

### Requirement: Main window access keys
The main window SHALL define the menu access keys File (Alt+F) and Help (Alt+H), with Create Expense Report (C), Exit (X), and About (A) inside the menus. It SHALL also define Email (Alt+E), Employee Number (Alt+N), Cost Center (Alt+C), Employees (Alt+M), and Create Expense Report (Alt+R). Pressing an access key on a label SHALL move focus to its target control.

#### Scenario: Open the File menu with the keyboard
- **GIVEN** the main window is shown
- **WHEN** the user presses Alt+F
- **THEN** the File menu opens

#### Scenario: Jump to the employee number
- **GIVEN** the main window is shown
- **WHEN** the user presses Alt+N
- **THEN** keyboard focus moves to the Employee Number field

### Requirement: Dialog and chart window access keys
The Create Expense Report dialog SHALL define Email Alias (Alt+A), Employee Number (Alt+N), Cost Center (Alt+C), Add Expense (Alt+E), View Chart (Alt+V), OK (Alt+O), and Cancel (Alt+C). The chart window SHALL define Close (Alt+C).

#### Scenario: Add an expense with the keyboard
- **GIVEN** the Create Expense Report dialog is open
- **WHEN** the user presses Alt+E
- **THEN** a new line item is added

### Requirement: Duplicate access key in the dialog
In the Create Expense Report dialog, Alt+C SHALL be shared by the Cost Center label and the Cancel button. Because the key is not unique, pressing it SHALL move focus between those targets and SHALL NOT activate Cancel.

#### Scenario: Press Alt+C in the dialog
- **GIVEN** the Create Expense Report dialog is open
- **WHEN** the user presses Alt+C
- **THEN** focus moves to the Cost Center field or the Cancel button
- **AND** the dialog stays open

### Requirement: Tooltips
Every control in the window content (text fields, drop-down, radio buttons, lists, grid, chart, and buttons) SHALL show a tooltip describing its purpose. Menu items SHALL NOT have tooltips.

#### Scenario: Hover over the create button
- **GIVEN** the main window is shown
- **WHEN** the user hovers over "Create Expense Report"
- **THEN** the tooltip "Opens a dialog for creating expense report" is shown

### Requirement: Radio group keyboard navigation
The employee type radio group SHALL be a single Tab stop. Arrow keys SHALL move between the options and wrap around at the ends.

#### Scenario: Wrap around the radio group
- **GIVEN** the Vendor radio button has keyboard focus
- **WHEN** the user presses the Right arrow key
- **THEN** focus moves to the FTE radio button

### Requirement: High-contrast support
When Windows high-contrast mode is on, the system SHALL use system colors for the expense grid background, column headers, cells, chart background, and input text. Employee list items SHALL show a dotted focus rectangle drawn in the window text color.

#### Scenario: Focus in high contrast
- **GIVEN** Windows high-contrast mode is on
- **WHEN** an employee list item receives keyboard focus
- **THEN** a dotted focus rectangle in the system window-text color is drawn around it

#### Scenario: Grid in high contrast
- **GIVEN** Windows high-contrast mode is on
- **WHEN** the Create Expense Report dialog is opened
- **THEN** the expense grid background uses the system control color instead of the blue gradient
