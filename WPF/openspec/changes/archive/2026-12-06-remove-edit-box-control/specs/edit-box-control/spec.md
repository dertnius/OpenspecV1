## REMOVED Requirements

### Requirement: Value and editing state
**Reason**: The `EditBox` control is not used by the application, so no user can reach this behavior.
**Migration**: None. The expense grid edits cells with its own built-in editing (see `expense-line-items`).

### Requirement: No default template
**Reason**: The control is removed together with its empty theme.
**Migration**: None.

### Requirement: Template contract
**Reason**: The control is removed; no consumer supplies a template.
**Migration**: None.

### Requirement: Enter editing mode
**Reason**: The control is removed; nothing in the application enters this editing mode.
**Migration**: None. In-place editing of expense rows is described by `expense-line-items`.

### Requirement: Leave editing mode
**Reason**: The control is removed; nothing in the application leaves this editing mode.
**Migration**: None. In-place editing of expense rows is described by `expense-line-items`.
