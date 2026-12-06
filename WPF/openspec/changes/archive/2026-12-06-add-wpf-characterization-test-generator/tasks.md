# Tasks

Scratch work goes to `<scratchpad>/testgen/<run>`, never into this repo's tree.

**Fixture `fx-expenseit`**: a copy of `WPF/ExpenseItDemo/` (source only), `WPF/system.md` as `docs/system.md`, the
inventory from `New-WpfSystemMd.ps1`, `WPF/openspec/` (specs only, no changes) and a `docs/spec-trace.md` that maps
the open gaps to their scenarios. No test project.

## 1. Script and draft mode

- [x] 1.1 Create `scripts/New-WpfCharacterizationTests.ps1`: help, `#Requires -Version 7.2`, `-Path`, `-AppProject`,
  `-Check`, `-Force`, input checks that exit 2 (no OpenSpec root, no specs, no WPF app or several, old target).
  Verify: `Get-Help` shows the synopsis and the four parameters; each input check exits 2 with a message naming the
  problem; with two WPF apps, `-AppProject` picks one.
- [x] 1.2 Draft mode writes the test project, harness, gate, one class per capability, the matrix and both agent
  files (design decisions 1 to 3, 5, 6).
  Verify: on `fx-expenseit`, 9 test classes and 77 skipped facts (one per scenario); the 2 traced gap scenarios
  carry `Gap=true`; `dotnet build -warnaserror` passes and the only failing test is the gate (77 rows to fill);
  a second run exits 1; two fresh runs give identical bytes (no BOM, no `\r`); without inventory and trace the
  draft still works (0 gap traits).

## 2. Check mode

- [x] 2.1 `-Check` with the checks in proposal.md. Exit 0 when all pass, 3 otherwise.
  Verify: the fresh scaffold exits 3 listing FILL and Skip. Copying this repo's test classes, `Seed.cs` and matrix
  into the fixture exits 0, which also proves the generated gate agrees with this repo's gate. Variants fail with one
  line each: a removed `Gap` trait, a `Skip` left, a manual row without a reason. `-Force` on the finished fixture
  adds no stub and leaves every test file and matrix row unchanged.

## 3. Agent, docs, gates, PR

- [x] 3.1 Run the test-writer agent on one capability of `fx-expenseit` (`expense-totals`), blind.
  Verify: `-Check` reports no failure for `expense-totals`; record model, duration and cost for the PR.
  Result: `copilot --agent test-writer` (claude-sonnet-5.5), 98 s, 29.54 AI Credits. It wrote `Seed.cs` and 5 window
  tests (5 passed, the `Gap` trait kept) and set 5 rows; `-Check` lists 0 lines for `expense-totals`. Its one denied
  shell call (`Remove-Item` of a scratch file) left a stray `.new` file, deleted by hand.
- [x] 3.2 Add one line to `AGENTS.md` under Commands. Run `openspec validate --strict`, the WPF and web builds and
  tests. Commit, push, open the PR against `blazor-rewrite`; update the wiki (order page and Blazor-Migration row).
  Verify: all green with unchanged test counts; the PR is open; the wiki pages show the new script.

## Workflow follow-up

- After merge: archive this change on a branch cut from the updated `blazor-rewrite`.
