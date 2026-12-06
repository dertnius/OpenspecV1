# Tasks

## 1. Directory

- [x] 1.1 Add `SeedData.Employees` and the `EmployeeDirectory` component (radio group FTE / CSG / Vendor with tooltips, FTE at start, filtered list with "Choose employee name.") on the main screen. Verify with e2e tests "Directory contents", "Filter by CSG", "Filter by Vendor", "Initial filter" and "Arrow keys change the filter"
- [x] 1.2 Keep the selection inside the component. Verify with the bUnit test "Select an employee"

## 2. Coverage and docs

- [x] 2.1 Add the `employee-directory` rows to `re-write/scenario-coverage.md`, add the lessons from the first three changes to `docs/blazor-migration-loop.md`, and mark the entry screen done in `WPF/system.md`. Verify that both coverage gates pass

## 3. Integration check

- [x] 3.1 Run the five gates from `docs/blazor-migration-loop.md` with `EVIDENCE_DIR=re-write/evidence/migrate-employee-directory-to-blazor-web`. Verify that all pass and one screenshot exists per e2e test

## Workflow follow-up

- Open a PR from `migrate-employee-directory-to-blazor-web` into `migrate-employee-profile-to-blazor-web` (stacked), with the evidence.
- After merge, archive with `/openspec-archive-change migrate-employee-directory-to-blazor-web --skip-specs`.
