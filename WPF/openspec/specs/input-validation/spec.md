# input-validation Specification

## Purpose
Defines the reusable input validation rules (email and number) used by the profile fields and the expense grid. Baseline captured from `Validation/EmailValidationrule.cs` and `Validation/NumberValidationrule.cs`.

## Requirements

### Requirement: Email validation
The email rule SHALL accept any value that contains a substring of the form `name@domain.tld`. The pattern is not anchored, so surrounding text is allowed and lists separated by `,` or `;` also match. Otherwise it SHALL fail with the message "<value> is not a valid email address."

#### Scenario: Single valid address
- **GIVEN** the email rule
- **WHEN** the value `jane.doe@contoso.com` is validated
- **THEN** validation succeeds

#### Scenario: Address list
- **GIVEN** the email rule
- **WHEN** the value `a@contoso.com; b@contoso.com` is validated
- **THEN** validation succeeds

#### Scenario: Surrounding text is accepted
- **GIVEN** the email rule
- **WHEN** the value `mail me at jane@contoso.com please` is validated
- **THEN** validation succeeds

#### Scenario: Invalid address
- **GIVEN** the email rule
- **WHEN** the value `jane.doe` is validated
- **THEN** validation fails with "jane.doe is not a valid email address."

### Requirement: Number validation
The number rule SHALL accept only values that parse as a 32-bit integer under the current culture. Leading and trailing whitespace and a leading sign are allowed, so negative values pass. Otherwise it SHALL fail with the message "<value> is not a number."

#### Scenario: Integer accepted
- **GIVEN** the number rule without a fixed length
- **WHEN** the value `45` is validated
- **THEN** validation succeeds

#### Scenario: Negative integer accepted
- **GIVEN** the number rule without a fixed length
- **WHEN** the value `-10` is validated
- **THEN** validation succeeds

#### Scenario: Non-number rejected
- **GIVEN** the number rule
- **WHEN** the value `12.5` is validated
- **THEN** validation fails with "12.5 is not a number."

### Requirement: Fixed-length numbers
When the number rule is configured with a fixed length, it SHALL also require the raw value to have exactly that many characters. A sign and whitespace count as characters. Otherwise it SHALL fail with "Number must be <length> digits long."

#### Scenario: Wrong length
- **GIVEN** the number rule with a fixed length of 5
- **WHEN** the value `1234` is validated
- **THEN** validation fails with "Number must be 5 digits long."

#### Scenario: Sign counts toward the length
- **GIVEN** the number rule with a fixed length of 5
- **WHEN** the value `-1234` is validated
- **THEN** validation succeeds

#### Scenario: Correct length
- **GIVEN** the number rule with a fixed length of 5
- **WHEN** the value `57304` is validated
- **THEN** validation succeeds

### Requirement: Rule usage
The Email field SHALL use the email rule. The Employee Number field SHALL use the number rule with a fixed length of 5. The Cost column SHALL use the number rule without a fixed length.

#### Scenario: Employee number uses fixed length
- **GIVEN** the main window is shown
- **WHEN** the user enters `999999` in the Employee Number field
- **THEN** the field is marked invalid with the reason "Number must be 5 digits long."
