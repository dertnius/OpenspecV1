# Tasks

## 1. Tooling

- [x] 1.1 Ask the user (ask first, per AGENTS.md) to install PowerShell 7 on this machine with
  `winget install Microsoft.PowerShell`, and whether to add `pwsh` to `.devcontainer` for the Linux run (task 4.2).
  Record both answers here.
  Verify: `pwsh -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'` prints 7.2 or later.
  Answers (2026-12-06): pwsh was already installed (7.7.0, from the Store alias in `WindowsApps`). No devcontainer
  change: the Linux run is a manual check for the user. The user merges the PR; the agent waits.

## 2. Script skeleton and discovery

- [x] 2.1 Create `scripts/New-WpfMigrationAgentsMd.ps1` with comment-based help, `#Requires -Version 7.2`,
  `-Path` (mandatory), `-OutDir`, `-WebStack BlazorMudBlazor|Blazor|Other` (default `BlazorMudBlazor`) and `-Force`.
  Exit 2 when `-Path` doesn't exist.
  Verify: `pwsh -NoProfile -File scripts/New-WpfMigrationAgentsMd.ps1 -?` shows the help; with a missing path it
  exits 2.
- [x] 2.2 Add discovery as in design.md decision 2: solutions, WPF projects, target framework, test projects and
  framework, views, view models, model and validation folders, generated files, OpenSpec root, default branch.
  Exclude `bin/`, `obj/`, `.git/`, `node_modules/` and dot-folders. Exit 2 when no WPF project is found.
  Verify: with `-Path WPF -OutDir <scratchpad>/out1`, the generated Layout names `ExpenseItDemo/ExpenseItDemo.csproj`,
  `net10.0-windows`, `ExpenseItDemo.Tests` (xunit), `MainWindow`, `CreateExpenseReportDialogBox`, `ViewChartWindow`
  and `Validation/`. With `-Path re-write` it exits 2.

## 3. Templates and output

- [x] 3.1 Write the `AGENTS.md` here-string with the six template sections (design.md decision 4), the GitLab
  wording, the web-stack conventions line, and the "More detail" link to `docs/wpf-web-migration.md`.
  Verify: the generated `AGENTS.md` has fewer than 150 lines; `Select-String` finds `glab mr create` and no
  `gh pr` or `github`. Run against a scratch fixture repo (one `FooApp.csproj` with `UseWPF`, one `MainWindow.xaml`),
  neither file contains `ExpenseIt` (against `-Path WPF` the name is a discovered fact, not a leak).
- [x] 3.2 Write the `docs/wpf-web-migration.md` here-string: sections 1 to 6 of design.md decision 4, with the
  lessons from `docs/blazor-migration-loop.md` and `harden-headless-migration-run` generalized, and the stack
  sections of decision 3.
  Verify: `-WebStack BlazorMudBlazor` output contains `mud-popover-open`; `-WebStack Blazor` output contains
  `IAsyncLifetime` and no `Mud`; `-WebStack Other` output contains neither, and its `AGENTS.md` has `<web stack>`.
- [x] 3.3 Write both files UTF-8 without BOM and with LF line endings. Refuse with exit 1 when either exists unless
  `-Force`. Warn at 150 or more lines in `AGENTS.md`.
  Verify: a second run into the same `-OutDir` exits 1 and leaves the files unchanged (same hash); with `-Force` it
  exits 0. The first three bytes of each file are not `EF BB BF`, and neither file contains `\r`.

## 4. Cross-platform check

- [x] 4.1 Run the script twice on Windows into two scratch folders and compare the outputs.
  Verify: `Get-FileHash` of each pair matches.
- [x] 4.2 If the user approved it in 1.1, add `pwsh` to `.devcontainer` and run the script there against `WPF/`.
  Otherwise record the Linux run as a manual check for the user.
  Verify: the Linux output hashes match the Windows output from 4.1, or the manual check is listed in the PR body.
  Done: no devcontainer change (user, 1.1). The Linux run is a manual check, listed in the PR body.

## 5. Docs, gates and PR

- [x] 5.1 Add one line under Commands in `AGENTS.md` that names `scripts/New-WpfMigrationAgentsMd.ps1` and what it
  writes.
  Verify: `Select-String -Path AGENTS.md -Pattern New-WpfMigrationAgentsMd` finds one line.
- [x] 5.2 Run the gates: `openspec validate add-wpf-migration-agents-md-generator --strict`,
  `openspec validate --specs --strict`, the WPF build and tests, and the web build and tests (Release).
  Scenario-coverage rows: none, because `skip_specs` adds no scenario. Evidence: the generated `AGENTS.md` and
  playbook for `-Path WPF`, attached to the PR as a collapsed block, not committed.
  Verify: all green, with test counts unchanged from `blazor-rewrite`.
- [ ] 5.3 Stage explicit paths, commit, push with `git push -u origin add-wpf-migration-agents-md-generator`, and
  open the PR against `blazor-rewrite`. The body links the change folder and lists any manual check from 4.2.
  Verify: the PR is open with base `blazor-rewrite`.

## Workflow follow-up

- After merge: archive this change.
