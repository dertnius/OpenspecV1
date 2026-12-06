# application-shell Specification

## Purpose
Defines how the ExpenseIt application starts, its main window, menu, and global commands (Create Expense Report, Exit, About). Baseline captured from the current implementation (`App.xaml`, `MainWindow.xaml`, `MainWindow.cs`).

## Requirements

### Requirement: Application startup
The application SHALL open its main screen on startup, titled "ExpenseIt Standalone". On the desktop, the main screen is a window centered on screen, with a minimum size of 480x260 and sized to its content. In the web app, the main screen is the page at the site root, and the browser shows "ExpenseIt Standalone" as the page title.

#### Scenario: Launch the application
- **GIVEN** the application is not running
- **WHEN** the user starts ExpenseIt
- **THEN** the main window titled "ExpenseIt Standalone" is shown centered on the screen
- **AND** the window is at least 480 pixels wide and 260 pixels high

#### Scenario: Open the web app
- **GIVEN** the web app is running
- **WHEN** the user opens the site root in a browser
- **THEN** the main screen is shown with the page title "ExpenseIt Standalone"
- **AND** the screen shows the heading "ExpenseIt Standalone" and the File and Help menus

### Requirement: Shared in-memory expense data
The application SHALL hold a single in-memory expense report per user session, and every screen of that session SHALL show and edit that same report. On the desktop, a session is one run of the application. In the web app, a session is one loaded page in one browser tab, and sessions MUST NOT share a report. The application MUST NOT persist data between sessions.

#### Scenario: Windows share one report
- **GIVEN** the user changed the Email field in the main window to `jane@contoso.com`
- **WHEN** the user opens the Create Expense Report dialog
- **THEN** the dialog shows `jane@contoso.com` as the email alias

#### Scenario: Data is not persisted
- **GIVEN** the user changed the expense report
- **WHEN** the application is closed and started again
- **THEN** the expense report contains the original seed data

#### Scenario: Reloading the page restores the seed data
- **GIVEN** the user changed the Email field in the web app to `jane@contoso.com`
- **WHEN** the user reloads the page
- **THEN** the Email field shows the seed value `Someone@example.com`

#### Scenario: Browser tabs have separate reports
- **GIVEN** the user changed the Email field in one browser tab to `jane@contoso.com`
- **WHEN** the user opens the web app in a second browser tab
- **THEN** the second tab shows the seed value `Someone@example.com`
- **AND** the first tab still shows `jane@contoso.com`

### Requirement: Main menu
The main screen SHALL show a menu bar with a File menu and a Help menu. On the desktop, the File menu contains "Create Expense Report..." and "Exit", separated by a separator. In the web app, the File menu contains only "Create Expense Report...". The Help menu contains "About ExpenseIt Standalone".

#### Scenario: Open the File menu
- **GIVEN** the main window is shown
- **WHEN** the user opens the File menu
- **THEN** the items "Create Expense Report...", a separator, and "Exit" are listed in that order

#### Scenario: Open the File menu in the web app
- **GIVEN** the main screen of the web app is shown
- **WHEN** the user opens the File menu
- **THEN** the only item listed is "Create Expense Report..."

#### Scenario: Open the Help menu
- **GIVEN** the main window is shown
- **WHEN** the user opens the Help menu
- **THEN** the item "About ExpenseIt Standalone" is listed

### Requirement: Open the Create Expense Report dialog
The application SHALL provide a Create Expense Report command, triggered from the File menu or the "Create Expense Report" button. On the desktop it SHALL also be triggered by the `Ctrl+Shift+C` shortcut; in the web app, by the command bar (see "Command bar"). The command SHALL open the Create Expense Report dialog modally, owned by the main screen: on the desktop as a window centered on the main window, in the web app as an overlay on the main screen.

#### Scenario: Open the dialog with the keyboard shortcut
- **GIVEN** the main window has focus
- **WHEN** the user presses `Ctrl+Shift+C`
- **THEN** the Create Expense Report dialog opens modally, centered on the main window

#### Scenario: Open the dialog from the button
- **GIVEN** the main window is shown
- **WHEN** the user clicks "Create Expense Report"
- **THEN** the Create Expense Report dialog opens modally

### Requirement: Command bar
In the web app, pressing `Ctrl+K` on the main screen SHALL open a command bar that lists the available commands and filters them by the typed text. Choosing a command, by clicking it or by pressing Enter for the first listed command, SHALL close the command bar and run the command. The command bar SHALL offer the command "Create Expense Report". Esc SHALL close the command bar without running a command.

#### Scenario: Open the command bar with Ctrl+K
- **GIVEN** the main screen of the web app is shown
- **WHEN** the user presses `Ctrl+K`
- **THEN** the command bar opens with focus in its search field
- **AND** it lists the command "Create Expense Report"

#### Scenario: Create Expense Report from the command bar
- **GIVEN** the command bar is open
- **WHEN** the user types `create` and presses Enter
- **THEN** the command bar closes
- **AND** the Create Expense Report dialog opens modally

### Requirement: Exit command
On the desktop, the File > Exit command SHALL close the main window, which ends the application. The web app SHALL NOT offer an Exit command, because the browser, not the page, closes a tab.

#### Scenario: Exit the application
- **GIVEN** the main window is shown
- **WHEN** the user selects File > Exit
- **THEN** the main window closes and the application ends

#### Scenario: No Exit in the web app
- **GIVEN** the main screen of the web app is shown
- **WHEN** the user opens the File menu
- **THEN** no "Exit" item is listed

### Requirement: About command
The Help > About command SHALL show a modal information message titled "ExpenseIt Standalone" with the text "ExpenseIt Standalone Sample Application, by the WPF SDK" and a single OK button. OK closes the message.

#### Scenario: Show the About box
- **GIVEN** the main window is shown
- **WHEN** the user selects Help > About ExpenseIt Standalone
- **THEN** an information message box with the About text and an OK button is shown
