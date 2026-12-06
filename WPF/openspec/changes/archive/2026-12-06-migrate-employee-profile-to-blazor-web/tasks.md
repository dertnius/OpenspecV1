# Tasks

## 1. Validation rules

- [x] 1.1 Port the email rule and the number rule to `re-write/src/ExpenseIt.Web/Validation/`. Verify with the 10 `input-validation` rule scenarios as unit tests

## 2. Profile fields

- [x] 2.1 Add `SeedData.CostCenters` and the `EmployeeProfile` component (Email, Employee Number, Cost Center, tooltips) on the main screen, committing only valid values. Verify with bUnit tests "Valid email updates the report", "Invalid email is not committed", "Five-digit number accepted", "Wrong length rejected" and "Choose a cost center"
- [x] 2.2 Red outline without on-screen text, message in the input's accessible description. Verify with e2e tests "Initial profile values", "Hover over an invalid email" and "Employee number uses fixed length"

## 3. Shell scenarios that needed report data

- [x] 3.1 Automate "Reloading the page restores the seed data" and "Browser tabs have separate reports" as e2e tests and flip their rows in `re-write/scenario-coverage.md` from manual to automated. Verify that the web gate passes

## 4. Coverage and docs

- [x] 4.1 Add the `employee-profile` and `input-validation` rows to `re-write/scenario-coverage.md` ("Profile values carried into the dialog" is `wpf-only`), and update the capability order in `docs/blazor-migration-loop.md`. Verify that both coverage gates pass

## 5. Integration check

- [x] 5.1 Run the five gates from `docs/blazor-migration-loop.md` with `EVIDENCE_DIR=re-write/evidence/migrate-employee-profile-to-blazor-web`. Verify that all pass and one screenshot exists per e2e test

## Workflow follow-up

- Open a PR from `migrate-employee-profile-to-blazor-web` into `add-blazor-web-shell` (stacked), with the evidence.
- After merge, archive with `/openspec-archive-change migrate-employee-profile-to-blazor-web`.
