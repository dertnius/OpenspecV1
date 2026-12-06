# Tasks

## 1. Approval, branch and project setup

- [x] 1.1 Confirm with the user that `FlaUI.Core` and `FlaUI.UIA3` may be added and that the AGENTS.md rule
  "Never launch the WPF app to verify behavior" may be reworded (both are "Ask first" or "Never" items). Verify: the
  user's answer is quoted in the PR description.
- [x] 1.2 Create branch `add-wpf-ui-baseline-capture` from `origin/blazor-rewrite`. Verify: `git branch --show-current`
  prints it.
- [x] 1.3 In AGENTS.md, reword the "Never launch the WPF app" rule to allow `WPF/ExpenseItDemo.UiTests` (the agent still
  never clicks around in the app by hand) and add the UI test and baseline commands, the `FFMPEG_PATH` and
  `EVIDENCE_DIR` variables, and the Focus Assist note. Verify: the documented commands match the script name and paths
  used in groups 2 and 4.
- [x] 1.4 Create `WPF/ExpenseItDemo.UiTests` (`net10.0-windows`, xUnit 2.9.3, `Microsoft.NET.Test.Sdk` 18.12.0,
  `FlaUI.Core`, `FlaUI.UIA3`, project reference to `ExpenseItDemo`). Add `WPF/evidence/**/*.mp4` to `.gitignore`.
  Verify: `dotnet build WPF/ExpenseItDemo.UiTests -warnaserror` succeeds and `ExpenseIt9.exe` is in its output folder.

## 2. UI harness (design D1 to D5)

- [x] 2.1 Add `Harness/AppSession`: launch `ExpenseIt9.exe`, wait for the main window, move it to a fixed position,
  bring windows to the foreground, close the app and kill it after a timeout. Add the single serial collection and the
  test case orderer (capability order, then scenario order in the spec file). Verify: harness smoke tests (not named
  as scenarios) launch and close the app, and no `ExpenseIt9` process is left after the run.
- [x] 2.2 Add `Harness/Evidence`: resolve `EVIDENCE_DIR` relative to the repo root (default `WPF/evidence/baseline`),
  capture the app's top-level windows as `<capability>--<scenario>--<nn>-<step>.png`, write `manifest.json`, and
  capture a screenshot when a test fails. Verify: a smoke test writes one PNG and one manifest entry; a deliberately
  failing local run leaves a failure PNG (not committed).
- [x] 2.3 Add the video collection fixture: find ffmpeg in `FFMPEG_PATH`, then `PATH`; record the primary screen with
  `InfoOverlay` showing the current scenario and step; write each test's start offset to the manifest; on a missing or
  failing ffmpeg, log one warning and go on. Verify: a smoke run with ffmpeg produces a playable `full-run.mp4`, and a
  run with `FFMPEG_PATH` pointing at a missing file passes with the warning and no video.

## 3. Coverage check (design D8)

- [x] 3.1 Let `scenario-coverage.md` rows carry several layers (`automated: window, ui`), make `SpecCoverageTests` read
  `[Fact(DisplayName = ...)]` names from `WPF/ExpenseItDemo.UiTests/**/*.cs` as layer `ui`, compare layer sets, and count
  the `ui` layer in `scenario-coverage-report.md`. Update the matrix legend. Verify: `dotnet test WPF/ExpenseItDemo.Tests`
  passes with no matrix rows changed yet, and fails with a clear message when a test name in the UI project is
  misspelled (checked locally, then reverted).

## 4. Report and PDF (design D7)

- [x] 4.1 Write `scripts/Run-WpfUiBaseline.ps1`: build with `-warnaserror`, warn that the desktop will be in use, run
  `dotnet test` on the UI project with `--logger trx` and `EVIDENCE_DIR`, build `report.html` from the TRX, the manifest
  and the spec scenario text (header: date, commit, resolution, DPI scale; one section per scenario with PASS/FAIL,
  screenshots and video offset), and print `testrun.pdf` with headless Edge. If Edge fails, keep `report.html` and say
  so. Verify: running it with only the harness smoke tests produces a PDF that shows them.

## 5. application-shell (9 scenarios)

- [x] 5.1 Add `ApplicationShellUiTests` for the 7 window rows and the 2 manual rows (Data is not persisted, Show the
  About box), with screenshots at each key step. Set the 7 rows to `automated: window, ui` and the 2 to
  `automated: ui`. If the real app differs from the spec, pin it with `Gap=true` and note it for a separate spec change.
  Verify: `dotnet test WPF/ExpenseItDemo.UiTests --filter "FullyQualifiedName~ApplicationShell"` and
  `dotnet test WPF/ExpenseItDemo.Tests` both pass.

## 6. employee-directory (6 scenarios)

- [x] 6.1 Add `EmployeeDirectoryUiTests` for the 5 window rows and Arrow keys change the filter (real arrow keys), with
  screenshots; update the 6 rows. Same Gap rule. Verify: the filtered UI run and the headless suite pass.

## 7. employee-profile (8 scenarios)

- [x] 7.1 Add `EmployeeProfileUiTests` for the 8 window rows, with screenshots that show the validation adorner and
  tooltip; update the 8 rows. Same Gap rule. Verify: the filtered UI run and the headless suite pass.

## 8. expense-line-items (8 scenarios)

- [x] 8.1 Add `ExpenseLineItemsUiTests` for the 8 window rows in the real modal dialog, with screenshots; update the
  8 rows. Same Gap rule. Verify: the filtered UI run and the headless suite pass.

## 9. expense-totals (5 scenarios)

- [x] 9.1 Add `ExpenseTotalsUiTests` for the 5 window rows, with screenshots; update the 5 rows. Same Gap rule.
  Verify: the filtered UI run and the headless suite pass.

## 10. expense-chart (6 scenarios)

- [x] 10.1 Add `ExpenseChartUiTests` for the 5 window rows and Chart windows close with the dialog, with screenshots;
  update the 6 rows. Same Gap rule. Verify: the filtered UI run and the headless suite pass.

## 11. expense-report-submission (6 scenarios)

- [x] 11.1 Add `ExpenseReportSubmissionUiTests` for Cancel after adding an expense and the 5 manual rows (MessageBox,
  DialogResult, Enter key in the modal dialog), with screenshots that show each MessageBox; update the 6 rows. Same Gap
  rule. Verify: the filtered UI run and the headless suite pass.

## 12. input-validation (1 scenario)

- [x] 12.1 Add `InputValidationUiTests` for Employee number uses fixed length, with screenshots; update the row. The
  10 model rows stay `automated: model`. Verify: the filtered UI run and the headless suite pass.

## 13. ui-accessibility (9 scenarios)

- [x] 13.1 Add `UiAccessibilityUiTests` for the 4 window rows and the 5 keyboard rows (File menu with the keyboard,
  Jump to the employee number, Add an expense with the keyboard, Press Alt+C in the dialog, Wrap around the radio
  group) with real key input and before/after screenshots; update the 9 rows. The two high-contrast rows stay `manual`.
  Same Gap rule. Verify: the filtered UI run and the headless suite pass.

## 14. Baseline run and integration

- [x] 14.1 Run `scripts/Run-WpfUiBaseline.ps1` with ffmpeg available. Verify: all 58 scenarios pass (or are pinned
  gaps), `testrun.pdf` has 58 scenario sections with screenshots and video offsets, `full-run.mp4` plays, and
  `git status` does not list the video.
- [x] 14.2 Run `openspec validate add-wpf-ui-baseline-capture --strict`, `openspec validate --specs --strict`,
  `dotnet build WPF/ExpenseItDemo/ExpenseItDemo.csproj -warnaserror`, `dotnet test WPF/ExpenseItDemo.Tests` and check
  `scenario-coverage-report.md` shows 58 `ui` scenarios and 2 manual. Verify: all pass.
- [x] 14.3 Commit the baseline screenshots, `manifest.json`, `report.html` and `testrun.pdf` under
  `WPF/evidence/baseline/`. Verify: `git ls-files WPF/evidence/baseline` lists them and no `.mp4`.

## Workflow follow-up

- Open a PR against `blazor-rewrite` that links `WPF/openspec/changes/add-wpf-ui-baseline-capture/`, quotes the
  approval from 1.1, lists any pinned gaps, and has `full-run.mp4` attached by hand.
- After merge, archive the change with `/openspec-archive-change add-wpf-ui-baseline-capture`.
- Later change: the side-by-side comparison with `re-write/evidence/` and the scenario pairing list.
