# employee-directory Specification

## Purpose
Defines the employee list in the main window: a fixed directory of employees that can be filtered by employment type (FTE, CSG, Vendor). Baseline captured from `MainWindow.xaml`, `MainWindow.cs`, and `App.xaml`. In the current behavior, selecting an employee does not affect the expense report.

## Requirements

### Requirement: Employee directory data
The application SHALL provide an in-memory employee directory containing:
Terry Adams (FTE, 1), Claire O'Donnell (FTE, 12345), Palle Peterson (FTE, 5678), Amy E. Alberts (CSG, 99222), and Stefan Hesse (Vendor, employee number `-`).

#### Scenario: Directory contents
- **GIVEN** the application has started
- **WHEN** each employee type filter is applied in turn
- **THEN** the five employees listed above appear in total, each under their own type

### Requirement: Employee type filter
The main window SHALL show the employee types FTE, CSG, and Vendor as a group of radio buttons. Only one type SHALL be selected at a time, and the employee list SHALL show only employees of the selected type.

#### Scenario: Filter by CSG
- **GIVEN** the main window is shown
- **WHEN** the user selects the CSG radio button
- **THEN** the employee list shows only "Amy E. Alberts"

#### Scenario: Filter by Vendor
- **GIVEN** the main window is shown
- **WHEN** the user selects the Vendor radio button
- **THEN** the employee list shows only "Stefan Hesse"

### Requirement: Default employee type
On startup, the FTE type SHALL be selected and the list SHALL show the FTE employees.

#### Scenario: Initial filter
- **GIVEN** the application has just started
- **WHEN** the main window is shown
- **THEN** the FTE radio button is checked
- **AND** the list shows Terry Adams, Claire O'Donnell, and Palle Peterson

### Requirement: Filter follows keyboard focus
When an employee type radio button receives keyboard focus, the system SHALL check it and refresh the employee list for that type.

#### Scenario: Arrow keys change the filter
- **GIVEN** the FTE radio button has keyboard focus
- **WHEN** the user presses the Right arrow key
- **THEN** the CSG radio button is checked
- **AND** the list shows only CSG employees

### Requirement: Selection is display-only
Selecting an employee in the list SHALL NOT change the expense report's alias, employee number, or cost center.

#### Scenario: Select an employee
- **GIVEN** the report's employee number is `57304`
- **WHEN** the user selects "Claire O'Donnell" in the employee list
- **THEN** the report's employee number is still `57304`
