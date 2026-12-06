# Proposal

## Why

`re-write/` is empty, so no capability can migrate yet. The web app needs its project, its MudBlazor frame
(main screen, menu, About), the per-user in-memory report, and a test setup that proves each migrated scenario,
before the first `migrate-<capability>-to-blazor-web` change can land. The shell is the first screen users see,
so it goes first.

## What Changes

- Add the Blazor web app in `re-write/` (.NET 10, Interactive Server, MudBlazor only) with the main screen at `/`,
  titled "ExpenseIt Standalone", a File menu and a Help menu.
- Help > About shows the same About text as the desktop app in a modal message with an OK button.
- File > Create Expense Report... and the "Create Expense Report" button are shown **disabled** with the tooltip
  "Not migrated yet" until the Create Expense Report dialog is migrated. The change that migrates the dialog enables them.
- The web app has **no Exit** item: a browser tab is closed by the browser, not by the page.
- Each browser session (tab) gets its own in-memory report with the seed data. Reloading the page starts over from the
  seed data. Nothing is persisted, as in the desktop app.
- Add a test project for the web app with two layers: **unit** (bUnit, no browser) and **e2e** (Playwright, a real
  Chromium against the running app). Tests are named `"<capability> / <Scenario>"`, like the WPF tests.
- Add a coverage gate for the web app with its own matrix, `re-write/scenario-coverage.md`. A scenario of a migrated
  capability is either automated, manual with a reason, or `wpf-only` with a reason.
- Teach the WPF coverage gate a `web-only` status, so scenarios that only describe the web app don't need a WPF test.
- Save e2e screenshots as evidence of each migrated scenario under `re-write/evidence/<change>/`.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `application-shell`: the requirements become host-neutral, with explicit desktop and web wording where the hosts
  differ. Startup (main screen at `/`), shared data (one report per session, reload resets), main menu (no Exit on the
  web), Create command (disabled on the web until the dialog migrates), Exit (desktop only), About (a modal message,
  the same text). Existing scenarios keep their headings, so the WPF tests still match them; web-only scenarios are added.

## Impact

- **New projects**: `re-write/src/ExpenseIt.Web` (`net10.0`, Blazor Web App, Interactive Server) and
  `re-write/tests/ExpenseIt.Web.Tests` (`net10.0`, xUnit).
- **New dependencies (AGENTS.md "Ask first")**: `MudBlazor` (allowed in `re-write/`), `bunit`, `Microsoft.Playwright`,
  plus `xunit`, `xunit.runner.visualstudio` and `Microsoft.NET.Test.Sdk` already used by the WPF tests.
  The user approved bUnit and Playwright on 2026-12-06, in place of FlaUI, which automates desktop UI and can't reach a
  browser page reliably. Copy this note into the PR description.
- **Playwright browsers**: the e2e layer needs Chromium, installed once per machine with
  `pwsh re-write/tests/ExpenseIt.Web.Tests/bin/Debug/net10.0/playwright.ps1 install chromium`.
- **WPF**: no production change. `ExpenseItDemo.Tests/SpecCoverageTests.cs` learns the `web-only` status, and
  `scenario-coverage.md` gets rows for the new web-only scenarios.
- **Docs**: `AGENTS.md` (build and test commands for the web app), `docs/blazor-migration-loop.md` (the repeatable
  per-capability loop).
- **Hosting**: IIS needs the ASP.NET Core Hosting Bundle and WebSockets for Interactive Server. Out of scope here.
