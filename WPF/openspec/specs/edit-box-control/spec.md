# edit-box-control Specification

## Purpose
Defines `EditBox`, a reusable control in `EditBoxControlLibrary` for in-place text editing inside a `ListView`/`GridView`. It switches between a read-only display mode and an editing mode. Baseline captured from `EditBox.cs` and `EditboxAdorner.cs`. In the current state, ExpenseItDemo references the library but does not use the control, and `Themes/Generic.xaml` defines no default style or template.

## Requirements

### Requirement: Value and editing state
The control SHALL expose a `Value` dependency property (object, default null) and an `IsEditing` dependency property (bool, default false). Callers SHALL NOT be able to assign `IsEditing` as a normal property; it changes through user interaction. The underlying dependency property SHALL stay writable, so a caller can still set it directly; doing so changes the state without showing or hiding the editing text box.

#### Scenario: Initial state
- **GIVEN** an EditBox has just been created
- **WHEN** its properties are read
- **THEN** `Value` is null and `IsEditing` is false

#### Scenario: Editing state set directly
- **GIVEN** an EditBox whose template has been applied, not in editing mode
- **WHEN** a caller sets the `IsEditing` dependency property to true directly
- **THEN** `IsEditing` is true
- **AND** the editing text box stays hidden and disabled

### Requirement: No default template
The library SHALL NOT provide a default template for the control. Without a template supplied by the consumer, the control SHALL render nothing and SHALL never enter editing mode.

#### Scenario: EditBox used without a template
- **GIVEN** an EditBox is placed in a ListView cell without a custom template
- **WHEN** the ListView is shown and the user clicks the cell
- **THEN** nothing is rendered for the EditBox and `IsEditing` stays false

### Requirement: Template contract
A consumer-supplied template SHALL contain a `TextBlock` named `PART_TextBlockPart`, and the control SHALL be placed inside a `ListViewItem`. When the template is applied, the control SHALL attach an adorner holding a `TextBox` over `PART_TextBlockPart`. The `TextBox` text SHALL be bound two-way to `PART_TextBlockPart.Text` and updated on every keystroke. In debug builds, a missing part or missing `ListViewItem` SHALL fail an assertion.

#### Scenario: Template supplies the text part
- **GIVEN** an EditBox whose template contains `PART_TextBlockPart`, hosted in a `ListViewItem`
- **WHEN** the template is applied
- **THEN** an editing `TextBox` adorner is attached to `PART_TextBlockPart`
- **AND** the `TextBox` is hidden and disabled until editing starts

### Requirement: Enter editing mode
On a left mouse button release that no other handler has already handled, the control SHALL switch to editing mode if either of these is true:
- The mouse entered the control while the row was already selected and has not left since.
- An earlier release over the control happened while the row was selected, and the mouse has not left since.

In editing mode, the `TextBox` SHALL receive keyboard focus. Right and middle mouse buttons SHALL be ignored.

#### Scenario: Click on a selected row
- **GIVEN** the row containing the EditBox is selected
- **WHEN** the user moves the mouse over the EditBox and clicks it
- **THEN** `IsEditing` becomes true and the editing text box gets focus

#### Scenario: First click selects, second click edits
- **GIVEN** the row containing the EditBox is not selected
- **WHEN** the user clicks the EditBox once and then clicks it again without moving the mouse out
- **THEN** after the first click `IsEditing` is false
- **AND** after the second click `IsEditing` is true

#### Scenario: Right click is ignored
- **GIVEN** the row containing the EditBox is selected
- **WHEN** the user right-clicks the EditBox
- **THEN** `IsEditing` stays false

### Requirement: Leave editing mode
The control SHALL switch back to display mode in any of these cases:
- The user presses Enter or F2.
- The editing `TextBox` loses keyboard focus.
- The mouse wheel is used over the containing `ListView`.
- The `ListView` scrolls while the left mouse button is pressed.
- The containing `ListView` or the template's parent element changes size.

Edits SHALL already have been applied as the user typed. Esc SHALL NOT revert them.

#### Scenario: Commit with Enter
- **GIVEN** the EditBox is in editing mode
- **WHEN** the user presses Enter
- **THEN** `IsEditing` becomes false

#### Scenario: Focus leaves the editor
- **GIVEN** the EditBox is in editing mode
- **WHEN** keyboard focus moves to another control
- **THEN** `IsEditing` becomes false

#### Scenario: Mouse wheel over the list
- **GIVEN** the EditBox is in editing mode
- **WHEN** the user turns the mouse wheel over the ListView
- **THEN** `IsEditing` becomes false
