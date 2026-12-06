## REMOVED Requirements

### Requirement: Create Expense Report command
**Reason**: Its last sentence and the scenario "Create is unavailable in the web app" held only until the Create Expense Report dialog was migrated to the web app. This change migrates it. The rest of the requirement moves, host-neutral, to "Open the Create Expense Report dialog", with its two other scenarios unchanged.
**Migration**: See "Open the Create Expense Report dialog" and "Command bar".

## ADDED Requirements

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
