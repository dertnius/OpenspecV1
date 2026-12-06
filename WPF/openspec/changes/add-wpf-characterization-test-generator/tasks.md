# Tasks

Scratch work goes to `<scratchpad>/testgen/<run>`, never into this repo's tree.

**Fixture `fx-expenseit`**: a copy of `WPF/ExpenseItDemo/` (source only), `WPF/system.md` as `docs/system.md`, the
inventory from `New-WpfSystemMd.ps1`, `WPF/openspec/` (specs only, no changes) and a `docs/spec-trace.md` that maps
the open gaps to their scenarios. No test project.

## 1. Script and draft mode

- [ ] 1.1 Create `scripts/New-WpfCharacterizationTests.ps1`: help, `#Requires -Version 7.2`, `-Path`, `-Check`,
  `-Force`, input checks that exit 2 (no specs, no inventory, no trace, no WPF project).
  Verify: `-?` shows the help; each input check exits 2 with a message naming the problem.
- [ ] 1.2 Draft mode writes the test project, harness, gate, one class per capability, the matrix and both agent
  files (design decisions 1 to 3, 5).
  Verify: on `fx-expenseit`, 9 test classes and 77 skipped facts (one per scenario); gap scenarios carry
  `Gap=true`; `dotnet build -warnaserror` and `dotnet test` of the generated project pass; a second run exits 1;
  two fresh runs give identical bytes.

## 2. Check mode

- [ ] 2.1 `-Check` with the checks in proposal.md. Exit 0 when all pass, 3 otherwise.
  Verify: the fresh scaffold exits 3 listing FILL and Skip. Copying this repo's test classes, `Seed.cs` and matrix
  into the fixture exits 0, which also proves the generated gate agrees with this repo's gate.

## 3. Agent, docs, gates, PR

- [ ] 3.1 Run the test-writer agent on one capability of `fx-expenseit` (`expense-totals`), blind.
  Verify: `-Check` reports no failure for `expense-totals`; record model, duration and cost for the PR.
- [ ] 3.2 Add one line to `AGENTS.md` under Commands. Run `openspec validate --strict`, the WPF and web builds and
  tests. Commit, push, open the PR against `blazor-rewrite`; update the wiki (order page and Blazor-Migration row).
  Verify: all green with unchanged test counts; the PR is open; the wiki pages show the new script.

## Workflow follow-up

- After merge: archive this change on a branch cut from the updated `blazor-rewrite`.
