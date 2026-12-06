# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- `WPF/ExpenseItDemo.Tests` runs in one STA thread and never calls `Application.Run`, so no window is shown. Its
  coverage check (`SpecCoverageTests`) reflects over its own assembly for `[Fact(DisplayName = ...)]` plus the `Layer`
  trait, and reads one layer per row from `scenario-coverage.md`.
- The app builds to `ExpenseIt9.exe` (`AssemblyName`), starts `MainWindow` through `StartupUri`, and sizes the main
  window to its content. Named controls (`x:Name`) appear as UIA AutomationIds; key fields also set
  `AutomationProperties.Name`.
- The Blazor e2e tests already save `<capability>--<scenario>.png` into `EVIDENCE_DIR`
  (`re-write/tests/ExpenseIt.Web.Tests/Harness/Evidence.cs`). The WPF evidence follows the same naming.
- There is no CI. `scripts/` already holds a PowerShell script (`Invoke-ImpactScan.ps1`).
- Python is not installed; Node, Edge and (per the user) ffmpeg are.

## Goals / Non-Goals

**Goals:**
- One command produces the full baseline: screenshots, `testrun.pdf`, and `full-run.mp4` when ffmpeg is found.
- Every run starts each scenario from a fresh app, so scenarios don't leak state into each other.
- The headless suite keeps its speed and stays window-free.

**Non-Goals:**
- Replacing the in-process window tests. Both layers keep asserting the same scenarios.
- Making the UI tests run on a locked screen, in a container or in CI.
- Pixel comparison between runs. The evidence is for people to read.

## Decisions

### D1: a separate test project, a fresh process per scenario

`WPF/ExpenseItDemo.UiTests` (`net10.0-windows`, xUnit 2.9.3 like the existing project) references `FlaUI.Core` and
`FlaUI.UIA3` and has a project reference to `ExpenseItDemo` only to build the exe next to it. Each test launches
`ExpenseIt9.exe` with `Application.Launch`, waits for the main window, runs the scenario, then closes the app (kills
it if it doesn't exit within a timeout). The window is not moved: the app centers it on the primary screen itself
(`application-shell / Launch the application`), which is already a fixed position for a given screen.

- Why a fresh process: the app keeps its report in memory (seed data in `App.xaml`). A new process is the only reset
  that doesn't need a test hook in the app, and "Data is not persisted" needs a real restart anyway.
- Alternative: one process for the whole run with an in-app reset. Rejected: it needs app code and hides restart
  behavior.
- Cost: about 1 to 2 seconds per scenario for start-up, roughly 2 minutes across 58 scenarios.

### D2: one serial collection, in spec order

All UI test classes join one xUnit collection with parallelization off: there is only one desktop, one mouse and one
keyboard focus. An assembly-level test case orderer runs the tests in the order of the capabilities and of the
scenarios inside each spec file, so the video and the PDF read like the specs.

- Alternative: xUnit's default order. Rejected: it is stable but arbitrary, and the video would jump between
  capabilities.

### D3: UIA3 for finding, real input for acting

Controls are found by AutomationId (`x:Name`), then by `AutomationProperties.Name`, then by control type and text. No
coordinates. Keyboard scenarios (access keys, arrow keys, Enter) use FlaUI's `Keyboard` with real input after the
target window is brought to the foreground. Waits use FlaUI's `Retry` with a timeout, never fixed sleeps.

- Why real input for keyboard scenarios: patterns such as `Invoke` skip focus and access-key handling, which is
  exactly what those scenarios describe.

### D4: evidence layout and naming

`EVIDENCE_DIR` works as in the Blazor tests: relative to the repo root, default `WPF/evidence/baseline`. Per run:

```
WPF/evidence/baseline/
  <capability>--<scenario>--<nn>-<step>.png   one per key step, capture of the app's top-level windows
  manifest.json                               per scenario: name, start time in the video, screenshot files
  full-run.mp4                                not committed (D6)
  report.html, testrun.pdf
```

Screenshots capture the app's own top-level windows (main window, dialog, chart window, MessageBox), not the screen,
so other windows and notifications never appear. A screenshot is also taken when a test fails, before the app closes.

### D5: one video of the whole run

A collection fixture starts FlaUI's `VideoRecorder` before the first test and stops it after the last. It records the
primary screen at a fixed frame rate through ffmpeg. FlaUI's `InfoOverlay` stamps `<capability> / <scenario>` and the
current step on every frame, and each test writes its start offset into `manifest.json`.

- Why the screen, not a window: the app opens dialogs and MessageBoxes of other sizes, and a video needs one frame
  size.
- ffmpeg is looked up in `FFMPEG_PATH`, then `PATH`. Without it, or if ffmpeg exits with an error, the fixture logs
  one warning and the run goes on without video. FlaUI's built-in ffmpeg download is not used.
- Alternative: one clip per scenario. Rejected by the user in favor of one full-run video; the start offsets in the PDF
  make it navigable.

### D6: commit screenshots and PDF, not the video

`WPF/evidence/**/*.mp4` goes into `.gitignore`. The video is attached to the PR by hand.

- Why: a full run is several minutes of screen video, likely 50 to 150 MB. Git keeps every committed version forever,
  and AGENTS.md forbids rewriting history, so a committed video can never be removed.
- Measured on the first baseline (2560 x 1600 at 150 %): the video is 29 MB for 6.5 minutes, the 92 screenshots are
  17 MB and the PDF 15 MB. The user chose to commit screenshots and PDF as they are (about 32 MB). Capturing at 100 %
  would roughly halve that if a later re-baseline needs to be smaller.
- Alternative: Git LFS. Possible later; it needs LFS on the remote and on every clone.

### D7: PDF built after the run, by a script

`scripts/Run-WpfUiBaseline.ps1`:
1. builds the app and `ExpenseItDemo.UiTests` with `-warnaserror`,
2. runs `dotnet test` on the UI project with `--logger trx` and `EVIDENCE_DIR` set,
3. joins the TRX outcomes, `manifest.json` and the GIVEN/WHEN/THEN text from `WPF/openspec/specs/` into
   `report.html` (a header with date, commit, screen resolution and DPI scale; one section per scenario),
4. prints it with `msedge --headless --print-to-pdf=testrun.pdf`.

- Why after the run: in xUnit 2 a test can't see its own outcome, and the TRX file has all outcomes in one place.
- Why Edge: it ships with Windows 11 and needs no package. Alternatives: QuestPDF (license terms) or PdfSharp (another
  dependency to approve).
- Why PowerShell: Python is not installed, `scripts/` already has a `.ps1`, and the run is Windows-only anyway.

### D8: coverage check reads UI test names from source

`scenario-coverage.md` allows several layers in one status: `automated: window, ui`. `SpecCoverageTests` compares the
set of layers in the row with the set it finds: its own assembly by reflection as today, plus `Layer=ui` for every
`[Fact(DisplayName = "...")]` found by regex in `WPF/ExpenseItDemo.UiTests/**/*.cs`. The report counts the UI layer.

- Why source, not a project reference: referencing a test project from another test project pulls FlaUI into the
  headless suite and makes the headless build depend on the UI project. The regex reads the same names the
  `"<capability> / <Scenario>"` rule already requires.
- Alternative: load the UI test DLL by path. Rejected: it breaks when the UI project isn't built.

## Risks / Trade-offs

- [Focus stolen by another app or a notification; keyboard tests fail] → bring the window to the foreground before each
  keyboard step, retry the wait, and turn on Focus Assist (Do Not Disturb) during baseline runs (noted in AGENTS.md).
- [Screen locks or the user touches the mouse during the run] → the run takes a few minutes; the script warns before it
  starts. Failed tests save a screenshot so the cause is visible.
- [Display scaling or resolution differs between machines] → the PDF header records resolution and DPI scale.
  Selectors don't use coordinates.
- [A UI test finds the real app differs from the spec] → pin it with `Gap=true` and fix the spec in its own change
  (AGENTS.md: never silently).
- [Edge headless blocked by policy on a managed machine] → `report.html` is still written and can be printed by hand.
- [Duplicate coverage between `window` and `ui` layers] → accepted. The window tests stay the fast, headless check; the
  UI tests are the visual baseline.

## Migration Plan

Additive. Rollback is removing `WPF/ExpenseItDemo.UiTests`, the script and the evidence folder, and restoring the
matrix rows to `window` / `manual`.

## Open Questions

- Video frame rate and quality: start at 10 fps with FlaUI's default quality and adjust after the first run if the file
  is too large or keyboard steps are hard to follow.
