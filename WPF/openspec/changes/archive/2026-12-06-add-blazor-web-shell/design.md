# Design

## Context

`re-write/` holds only `.gitkeep`. The WPF shell is `App.xaml` (resources, `StartupUri`) and `MainWindow` (menu,
routed commands, About message box). The data is one `ExpenseReport` resource shared by every window.
`ExpenseItDemo.Tests` pins this behavior, and its `SpecCoverageTests` fails when a scenario in a main spec or an open
change's delta has neither a WPF test nor a manual row. That gate covers the WPF app only, so the web app needs its own.

The specs stay the contract for both apps while both run. Existing scenarios keep their headings, so their WPF tests
still match. In existing scenarios, "main window" also means the web app's main screen.

## Goals / Non-Goals

**Goals:**
- A web project that the next changes add screens to, without reworking the frame.
- Tests that prove each migrated scenario in a real browser, with screenshots as evidence.
- One coverage rule for both apps: every scenario has a test, a manual row, or an explicit "other app only" row.

**Non-Goals:**
- The profile fields and the employee directory (the next two changes) and the dialog and chart.
- `ui-accessibility` (access keys, high contrast). It migrates as its own capability later.
- IIS deployment, authentication, and shared code between the two apps.

## Decisions

### 1. Project layout: one web project, one test project

```
re-write/
  ExpenseIt.Web.slnx
  src/ExpenseIt.Web/            Blazor Web App, net10.0, Interactive Server
    Model/                      ExpenseReport, LineItem (ported, no WPF types)
    Data/                       SeedData (the App.xaml resources as C#)
    Components/Layout/          MainLayout: MudLayout, app bar, menus, providers
    Components/Pages/Home.razor main screen at "/"
  tests/ExpenseIt.Web.Tests/    xUnit; Layer=unit (bUnit) and Layer=e2e (Playwright)
  scenario-coverage.md          web coverage matrix
  evidence/<change>/            e2e screenshots, committed
```

One test project keeps a single coverage gate that sees every `[Fact]`. The `Layer` trait filters the run
(`--filter Layer=unit`). Alternative: separate unit and e2e projects. Rejected because the gate would have to load both
assemblies.

### 2. Interactive Server, global render mode

`Routes` and `HeadOutlet` render with `InteractiveServer`, so MudBlazor's popover, dialog and tooltip providers in the
layout are interactive everywhere. It fits the IIS + WebSockets target in `docs/wpf-to-blazor-sequence.html`.
Alternative: WebAssembly. Rejected for now because it would need an API to share state, and the app has none.

### 3. One report per circuit: a scoped service

`ExpenseReport` is registered **scoped**. In Interactive Server that means one instance per circuit, which is one
loaded page in one tab. A reload starts a new circuit, and with it a fresh report from `SeedData`. A singleton would
share one report between all users. This is the web reading of "Shared in-memory expense data".

### 4. Port the model and the seed data, don't share them

`ExpenseReport` and `LineItem` are ported to plain C# (`INotifyPropertyChanged`, no WPF types), and the `App.xaml`
seed data becomes `SeedData`. Alternative: a shared class library referenced by both apps. Rejected because the WPF
model lives in a `net10.0-windows` WinExe, and extracting it would change the WPF app, which this change must not do.
Drift between the two copies is caught by the tests: both test suites assert the same seed values from the same specs.

### 5. MudBlazor mapping for the shell

| WPF | MudBlazor |
|---|---|
| `Menu` with File and Help | `MudAppBar` with two `MudMenu`s (`Label="File"`, `Label="Help"`) |
| `MenuItem` Create (disabled) | `MudMenuItem Disabled="true"`. A disabled menu item can't show a tooltip, so the tooltip sits on the button |
| About `MessageBox` | `IDialogService.ShowMessageBoxAsync(title, text, yesText: "OK")` |
| "Create Expense Report" button | `MudButton Disabled="true"` inside `MudTooltip Text="Not migrated yet"`. A disabled button gets no pointer events, so the tooltip wraps it |
| Window title | `<PageTitle>` and the app bar heading |

### 6. Tests: bUnit for components, Playwright for the browser

- **unit**: bUnit renders a component with MudBlazor services and a fake `IDialogService` when needed. Fast, no browser.
- **e2e**: an xUnit collection fixture starts the built web app as a child process on a free local port
  (`dotnet ExpenseIt.Web.dll --urls http://127.0.0.1:<port>`), waits for HTTP 200, and runs Playwright Chromium
  headless. Every e2e test ends with a full-page screenshot saved to `re-write/evidence/<change>/<test>.png` when
  `EVIDENCE_DIR` is set. Without the variable, screenshots go to the test output folder.
  - Alternative: `WebApplicationFactory`. Rejected because its in-memory server has no socket for the browser.
  - Alternative: FlaUI. Rejected because it automates desktop UI and can't reach page content reliably (see proposal).
- Test names follow the WPF convention: `[Fact(DisplayName = "<capability> / <Scenario>")]` with
  `[Trait("Layer", "unit" | "e2e")]`.

### 7. Coverage gates for two apps

- **Web gate** (`ExpenseIt.Web.Tests/SpecCoverageTests`): reads the main specs and the open deltas under
  `WPF/openspec/`, but only for capabilities that have a row in `re-write/scenario-coverage.md`. A capability starts
  being checked when its migration change adds its rows. Each scenario of a checked capability needs exactly one row:
  `automated: unit|e2e` (a matching test exists), `manual` (with a reason), or `wpf-only` (with a reason).
- **WPF gate**: gains a `web-only` status with a reason. A scenario that only describes the web app gets
  `web-only` and no WPF test. Nothing else changes.

### 8. Evidence

E2E screenshots are the evidence of a working migration: they are committed under `re-write/evidence/<change>/` and
linked from the PR. The PR also carries the test summary (counts per layer) and the coverage report written by the
web gate (`scenario-coverage-report.md`, copied into the evidence folder).

## Risks / Trade-offs

- [Playwright needs a downloaded Chromium] → Install it once per machine (command in `AGENTS.md`). The e2e tests fail
  with Playwright's install hint if it is missing.
- [Port collisions or a slow start in e2e] → The fixture picks a free port and waits up to 30 seconds for the app.
- [Two copies of the model can drift] → Both suites test the same spec scenarios. A shared library can come later.
- [The web gate depends on the WPF folder layout] → It finds `openspec/specs` by walking up to the repo root and
  into `WPF/`, and fails with a clear message if it can't.
- [Ctrl+Shift+C opens DevTools in Chrome and Edge] → Not needed while Create is disabled. The dialog's migration
  change decides the web shortcut.

## Migration Plan

The WPF app keeps running unchanged. The web app is not deployed by this change. Rollback: revert the PR.
