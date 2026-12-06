## MODIFIED Requirements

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
