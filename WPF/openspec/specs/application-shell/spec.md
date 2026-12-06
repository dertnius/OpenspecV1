# application-shell Specification

## Purpose
Defines how the ExpenseIt application starts, its main window, menu, and global commands (Create Expense Report, Exit, About). Baseline captured from the current implementation (`App.xaml`, `MainWindow.xaml`, `MainWindow.cs`).

## Requirements

### Requirement: Application startup
The application SHALL open `MainWindow` on startup, titled "ExpenseIt Standalone", centered on screen, with a minimum size of 480x260 and sized to its content.

#### Scenario: Launch the application
- **GIVEN** the application is not running
- **WHEN** the user starts ExpenseIt
- **THEN** the main window titled "ExpenseIt Standalone" is shown centered on the screen
- **AND** the window is at least 480 pixels wide and 260 pixels high

### Requirement: Shared in-memory expense data
The application SHALL hold a single in-memory expense report (`ExpenseData`) as an application resource, and every window SHALL bind to that same instance. The application MUST NOT persist data between sessions.

#### Scenario: Windows share one report
- **GIVEN** the user changed the Email field in the main window to `jane@contoso.com`
- **WHEN** the user opens the Create Expense Report dialog
- **THEN** the dialog shows `jane@contoso.com` as the email alias

#### Scenario: Data is not persisted
- **GIVEN** the user changed the expense report
- **WHEN** the application is closed and started again
- **THEN** the expense report contains the original seed data

### Requirement: Main menu
The main window SHALL show a menu bar with a File menu containing "Create Expense Report..." and "Exit" separated by a separator, and a Help menu containing "About ExpenseIt Standalone".

#### Scenario: Open the File menu
- **GIVEN** the main window is shown
- **WHEN** the user opens the File menu
- **THEN** the items "Create Expense Report...", a separator, and "Exit" are listed in that order

#### Scenario: Open the Help menu
- **GIVEN** the main window is shown
- **WHEN** the user opens the Help menu
- **THEN** the item "About ExpenseIt Standalone" is listed

### Requirement: Create Expense Report command
The application SHALL provide a Create Expense Report command, triggered from the File menu, the "Create Expense Report" button, or the `Ctrl+Shift+C` shortcut. The command SHALL open the Create Expense Report dialog modally, owned by the main window.

#### Scenario: Open the dialog with the keyboard shortcut
- **GIVEN** the main window has focus
- **WHEN** the user presses `Ctrl+Shift+C`
- **THEN** the Create Expense Report dialog opens modally, centered on the main window

#### Scenario: Open the dialog from the button
- **GIVEN** the main window is shown
- **WHEN** the user clicks "Create Expense Report"
- **THEN** the Create Expense Report dialog opens modally

### Requirement: Exit command
The File > Exit command SHALL close the main window, which ends the application.

#### Scenario: Exit the application
- **GIVEN** the main window is shown
- **WHEN** the user selects File > Exit
- **THEN** the main window closes and the application ends

### Requirement: About command
The Help > About command SHALL show an information message box titled "ExpenseIt Standalone" with the text "ExpenseIt Standalone Sample Application, by the WPF SDK" and a single OK button.

#### Scenario: Show the About box
- **GIVEN** the main window is shown
- **WHEN** the user selects Help > About ExpenseIt Standalone
- **THEN** an information message box with the About text and an OK button is shown
