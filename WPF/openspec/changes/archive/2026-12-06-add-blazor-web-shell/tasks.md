# Tasks

## 1. Project setup

- [x] 1.1 Create `re-write/src/ExpenseIt.Web` from the `blazor` template (Interactive Server, empty) with MudBlazor, and `re-write/ExpenseIt.Web.slnx`. Verify that `dotnet build re-write/ExpenseIt.Web.slnx -warnaserror` succeeds
- [x] 1.2 Create `re-write/tests/ExpenseIt.Web.Tests` (xUnit, `bunit`, `Microsoft.Playwright`) referencing the web project, install Playwright Chromium, and verify that `dotnet test re-write/ExpenseIt.Web.slnx` runs with 0 failures

## 2. Model, seed data and session scope

- [x] 2.1 Port `ExpenseReport` and `LineItem` to `Model/` and the App.xaml seed data to `Data/SeedData`, register `ExpenseReport` as scoped. Verify with a unit test that two DI scopes get different reports, both with the seed values

## 3. Shell UI

- [x] 3.1 `MainLayout` with MudBlazor providers, `MudAppBar`, File menu (disabled Create item, no Exit) and Help menu (About). Verify with e2e tests "Open the web app", "Open the File menu in the web app", "No Exit in the web app" and "Open the Help menu"
- [x] 3.2 About message through `IDialogService`. Verify with the e2e test "Show the About box" (the message shows the title, the text and OK, and OK closes it)
- [x] 3.3 `Home.razor` at `/` with the disabled "Create Expense Report" button and its "Not migrated yet" tooltip. Verify with the e2e test "Create is unavailable in the web app"

## 4. Coverage gates and evidence

- [x] 4.1 Add the web `SpecCoverageTests` and `re-write/scenario-coverage.md` with every `application-shell` scenario (automated, manual or `wpf-only`, each with a reason where required). Verify that the gate passes and writes `scenario-coverage-report.md`
- [x] 4.2 Add the `web-only` status to the WPF `SpecCoverageTests` and the web-only rows to `WPF/ExpenseItDemo.Tests/scenario-coverage.md`. Verify that `dotnet test WPF/ExpenseItDemo.Tests` passes
- [x] 4.3 Save e2e screenshots to `re-write/evidence/add-blazor-web-shell/` with `EVIDENCE_DIR`, and copy the coverage report there. Verify that one screenshot exists per e2e test

## 5. Documentation

- [x] 5.1 Update `AGENTS.md` (build and test commands for the web app, Playwright install) and write `docs/blazor-migration-loop.md` (the repeatable per-capability loop). Verify that every documented command runs as written

## 6. Integration check

- [x] 6.1 Run `openspec validate add-blazor-web-shell --strict`, `dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror`, `dotnet test WPF/ExpenseItDemo.Tests`, `dotnet build re-write/ExpenseIt.Web.slnx -warnaserror` and `dotnet test re-write/ExpenseIt.Web.slnx`. Verify that all succeed

## Workflow follow-up

- Open a PR from `add-blazor-web-shell` into `blazor-rewrite`, link the change folder and the evidence, and list the manual scenarios.
- After merge, archive with `/openspec-archive-change add-blazor-web-shell`.
