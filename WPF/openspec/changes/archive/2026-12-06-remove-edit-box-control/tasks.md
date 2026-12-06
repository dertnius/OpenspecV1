# Tasks

## 1. Spec

- [x] 1.1 REMOVED delta for all 5 `edit-box-control` requirements, each with Reason and Migration, and `retire_capabilities: true` in `.openspec.yaml`. Verify with `openspec validate remove-edit-box-control --strict`

## 2. Coverage gate

- [x] 2.1 Make the WPF `SpecCoverageTests` skip main-spec scenarios whose requirement an open change removes. Verify that the gate passes once the tests and matrix rows are gone

## 3. Removal

- [x] 3.1 Delete `WPF/EditBoxControlLibrary/`, its project references in `ExpenseItDemo` and `ExpenseItDemo.Tests`, and its `coverage.runsettings` entry. Verify with `dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror`
- [x] 3.2 Delete `EditBoxControlTests` and the 10 `edit-box-control` rows of `scenario-coverage.md`. Verify that `dotnet test WPF/ExpenseItDemo.Tests` passes (58 tests)

## 4. Docs

- [x] 4.1 Update `WPF/system.md` (layout, capability map, section 10, gaps 1 and 11) and `AGENTS.md` (layout, "Ask first"). Verify that a repo grep for `EditBox` outside `bin/`, `obj/`, archives and eval results finds only history notes

## Workflow follow-up

- Open a PR from `remove-edit-box-control` into `blazor-rewrite`; note the user's approval (2026-12-06) for deleting the library.
- After merge, archive with `/openspec-archive-change remove-edit-box-control`; it deletes `openspec/specs/edit-box-control/spec.md`.
- On the migration stack, drop the `edit-box-control` row from `docs/blazor-migration-loop.md`'s capability order.
