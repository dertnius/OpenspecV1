# Tasks

Scratch output goes to `<scratchpad>/sysmd/<run>`, never into this repo's tree. Run the script with
`pwsh -NoProfile -File scripts/New-WpfSystemMd.ps1` from the repo root.

## 1. Branch and skeleton

- [x] 1.1 Create the branch `add-wpf-system-md-generator` from `blazor-rewrite` (one change per branch) and commit
  this change folder to it.
  Verify: `git branch --show-current` prints `add-wpf-system-md-generator`, and `git log -1 --stat` lists only files
  under `WPF/openspec/changes/add-wpf-system-md-generator/`.
- [x] 1.2 Create `scripts/New-WpfSystemMd.ps1` with comment-based help, `#Requires -Version 7.2`, `-Path`
  (mandatory), `-OutDir`, `-Eval`, `-Force`, and the helpers copied from `New-WpfMigrationAgentsMd.ps1` (file walk with
  its exclusions, ordinal sort, relative paths, UTF-8 without BOM and LF writer) with a comment naming the source
  (design decision 7). Exit 2 for a missing path or no WPF project.
  Verify: `-?` shows the help; a missing path exits 2; `-Path re-write` exits 2.

## 2. Inventory

- [x] 2.1 Discover projects, startup, views and navigation (design decision 2, first five rows), with `file:line`
  evidence, and write `docs/wpf-inventory.json` in the stable shape of decision 3.
  Verify: with `-Path WPF`, the JSON has `schemaVersion` 1; project `ExpenseItDemo` with `WinExe`, `ExpenseIt9`,
  `net10.0-windows`; startup `MainWindow`; views `CreateExpenseReportDialogBox`, `MainWindow`, `ViewChartWindow`;
  edges `MainWindow -> CreateExpenseReportDialogBox` modal and `CreateExpenseReportDialogBox -> ViewChartWindow`
  modeless, both with an owner.
- [x] 2.2 Discover commands, gestures, menus and access keys, with duplicates flagged per view.
  Verify: with `-Path WPF`, a command `CreateExpenseReport` with gesture `Ctrl+Shift+C`, defined at `MainWindow.cs:21` (the gesture is added on line 22; the inventory records the definition); menus
  `File > Exit` and `Help > About`; a duplicate access key `C` in `CreateExpenseReportDialogBox` (Cost Center and
  Cancel), and none in `MainWindow`.
- [x] 2.3 Discover validation rules and their uses, data providers with inline records, model classes, persistence
  and the other gap hints; collect XAML parse errors without stopping.
  Verify: with `-Path WPF`, rules `EmailValidationRule` and `NumberValidationRule`, each with its binding paths; an
  unanchored-regex hint in `Validation/EmailValidationrule.cs`; providers `CostCenters` and `Employees`, with
  `Amy E. Alberts` among the records; `persistence` is empty. A scratch fixture with one malformed `.xaml` lists it under
  `parseErrors` and still exits 0.
- [x] 2.4 Check the MVVM path on a scratch fixture repo: one `UseWPF` project, a `MainWindow.xaml` with
  `Command="{Binding SaveCommand}"`, a `MainViewModel` with a `RelayCommand SaveCommand`, a `Frame.Navigate` call, and
  a `File.WriteAllText` call.
  Verify: the inventory lists `MainViewModel` as a view model, `SaveCommand` as a command without a gesture, a
  `navigate` edge, and one `persistence` entry. Neither output file contains `ExpenseIt`.

## 3. Skeleton, fill instructions and eval

- [x] 3.1 Write `docs/system.md` from the inventory (design decision 4): sections in the order of `WPF/system.md`, the
  ASCII layout diagram, candidate capability rows, and the gap hints as possible gaps. Every hole is
  `<!-- FILL: ...; sources: ... -->` on its own line.
  Verify: with `-Path WPF`, the skeleton names every view, gesture, rule and provider found in 2.1 to 2.3; the
  candidate map contains `application-shell`, `input-validation` and `ui-accessibility`; `Select-String 'FILL:'` finds at
  least one hole per candidate capability; the file has no character above U+007F outside FILL comments. Write
  `<scratchpad>/sysmd/compare.md`, a side-by-side list of `WPF/system.md` facts the skeleton has and misses, for the PR.
- [x] 3.2 Write `docs/system-md-fill.md` with the rules of design decision 5.
  Verify: the file names `wpf-inventory.json`, `file:line`, `FILL:`, "Unverified at runtime" and the placeholder rule
  for personal data; it contains no `ExpenseIt`.
- [x] 3.3 With `-Eval`, write `evals/system-md/eval.yaml` (design decision 6), and leave out a stimulus whose fact is
  missing.
  Verify: with `-Path WPF -Eval`, the eval has six stimuli whose `output-contains` substrings are
  `STARTUP=MainWindow`, `COMMAND=Create Expense Report` (the command's menu text, which a reader of the doc uses),
  `MODAL=CreateExpenseReportDialogBox`, `EmailValidationRule`, `DUPLICATE=Alt+C` and `PERSISTENCE=none`; on the MVVM
  fixture, the key gesture stimulus is missing. vally 0.22 has no dry-run (`vally lint` checks skills only), so the
  file is validated by the real run in 3.4.
- [x] 3.4 Run the fill step once by hand against the `-Path WPF` output in scratch (an agent following
  `docs/system-md-fill.md`), then run the generated eval on it.
  Verify: `Select-String 'FILL:'` finds nothing in the filled file, and the vally run passes; record the result
  (pass count, model, tokens) for the PR. This is a manual check if vally or an agent isn't available headless.
  Done on a public GitHub repo instead (the user asked for one): `File-New-Project/EarTrumpet` at `00aaa16`, a .NET
  Framework 4.6.2 WPF tray app. The fill agent answered 13 of 13 holes (0 `FILL:` left), and the generated eval
  passed 2/2 stimuli, 4/4 graders (claude-sonnet-5.5, about 207k tokens, about $0.18). The `-Path WPF` fill run was
  stopped by the user before it wrote anything; it is not repeated. The fill agent's feedback led to fixes in
  the scan: legacy project detection, startup via `x:Class`, `created` edges, registry and app-data persistence,
  event bindings, lone-CR line numbers. It also led to fixes in the fill rules: moving facts, an "Inventory
  corrections" list, tray apps, extra executables, add-ons, and detail level.

## 4. Safety and reproducibility

- [x] 4.1 Refuse to overwrite: exit 1 and write nothing when any output exists, unless `-Force`.
  Verify: a second run into the same `-OutDir` exits 1 and every output's hash is unchanged; with `-Force` it exits 0.
- [x] 4.2 Run the script twice on Windows into two scratch folders, and once in a different working directory.
  Verify: `Get-FileHash` of each output pair matches; no output has a BOM or `\r`; the JSON contains no absolute path
  (no `:\` and no leading `/` in any `file` value). The Linux run is a manual check for the user, listed in the PR body.

## 5. Docs, gates and PR

- [x] 5.1 Add one line under Commands in `AGENTS.md` that names `scripts/New-WpfSystemMd.ps1`, what it writes, and
  the fill step.
  Verify: `Select-String -Path AGENTS.md -Pattern New-WpfSystemMd` finds one line.
- [x] 5.2 Run the gates: `openspec validate add-wpf-system-md-generator --strict`, `openspec validate --specs --strict`,
  the WPF build and tests, and the web build and tests (Release). Scenario-coverage rows: none, because `skip_specs`
  adds no scenario. Evidence: the `-Path WPF` skeleton, `compare.md` and the 3.4 result, attached to the PR as
  collapsed blocks, not committed.
  Verify: all green, with test counts unchanged from `blazor-rewrite`.
- [x] 5.3 Stage explicit paths, commit, push with `git push -u origin add-wpf-system-md-generator`, and open the PR
  against `blazor-rewrite`. The body links the change folder and lists the manual checks (Linux run, 3.4 if manual).
  Verify: the PR is open with base `blazor-rewrite`.

## Workflow follow-up

- After merge: archive this change.
- Possible follow-up change: make `New-WpfMigrationAgentsMd.ps1` link `docs/system.md` when it exists.
