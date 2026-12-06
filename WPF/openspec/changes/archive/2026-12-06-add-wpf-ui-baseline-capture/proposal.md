# Proposal

## Why

The Blazor rewrite has to match the WPF app, but nobody can see what the WPF app actually does today. The
characterization tests build its windows in memory and never show them, so menus, tooltips, MessageBoxes, modal dialogs
and validation adorners are never rendered, and 16 scenarios are walked by hand only. The user wants a visual
baseline of the current WPF behavior, recorded before the remaining migrations land, so each Blazor screen can later be
compared with it.

## What Changes

- Add a new test project `WPF/ExpenseItDemo.UiTests` that launches the real `ExpenseIt9.exe` and drives it through
  UI Automation with FlaUI (`FlaUI.Core`, `FlaUI.UIA3`). Tests carry `Layer=ui` and use the existing naming rule
  `"<capability> / <Scenario>"`, one test class per capability.
- Walk every scenario that is visible in the UI: the 44 `automated: window` rows and 14 of the 16 `manual` rows, 58 in
  all. Each walk asserts its THEN. Not covered: the 10 `model` rows (no UI), the `web-only` rows, and the two
  high-contrast rows of `ui-accessibility`, which stay manual.
- Capture evidence of each run in `EVIDENCE_DIR` (default `WPF/evidence/baseline/`):
  - a screenshot of the app's windows at each key step of every scenario,
  - one video of the full run (`full-run.mp4`) through ffmpeg, with the current scenario stamped on every frame,
  - `testrun.pdf`: for each scenario its GIVEN/WHEN/THEN, PASS/FAIL, screenshots and its start time in the video,
    printed from HTML by headless Microsoft Edge.
- The video is optional at run time: ffmpeg is found through `FFMPEG_PATH`, then `PATH`. Without it the run logs one
  warning and still produces screenshots and the PDF.
- Extend the coverage check: `scenario-coverage.md` can list more than one layer per row (for example
  `automated: window, ui`), the 14 manual rows become `automated: ui`, and `SpecCoverageTests` also reads the test
  names of the UI test assembly.
- Reword the AGENTS.md rule "Never launch the WPF app to verify behavior" so the UI test project may launch it, and
  add the UI test and evidence commands to AGENTS.md.
- Commit the first baseline (screenshots and PDF) under `WPF/evidence/baseline/`. The video is not committed; see
  design.md.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. Test tooling and evidence only, so `.openspec.yaml` sets `skip_specs: true`. If a UI test shows that the real app
differs from a spec, that is pinned as a `Gap=true` test and fixed in the spec through its own change, not here.

## Impact

- **Users and apps**: none. No code in `WPF/ExpenseItDemo/` or `re-write/` changes.
- **Tests**: new project `WPF/ExpenseItDemo.UiTests`. `WPF/ExpenseItDemo.Tests` stays headless; its coverage check also
  reads the UI test names, and `scenario-coverage.md` is updated. New script `scripts/Run-WpfUiBaseline.ps1` runs the
  UI tests and builds the PDF.
- **Dependencies (needs approval)**: NuGet `FlaUI.Core` and `FlaUI.UIA3`. External tools that are not packages:
  `ffmpeg.exe` (already on the user's machine) and Microsoft Edge (part of Windows 11).
- **Running**: the UI tests need an unlocked, interactive desktop. Windows open on screen while they run, and the
  machine can't be used meanwhile. There is no CI, so they run locally only.
- **Docs**: `AGENTS.md` (boundary rule and commands).
- **Out of scope**: the side-by-side comparison with the Blazor app and the scenario pairing list (a later change),
  screenshots for the Blazor bUnit scenarios, and the two high-contrast scenarios.
