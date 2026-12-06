# Proposal

## Why

What this repo learned while moving ExpenseIt from WPF to Blazor is spread across `AGENTS.md`,
`docs/blazor-migration-loop.md`, `docs/blazor-migration-run-report.md`, the skill and the archived changes. Most of it
applies to any WPF application that moves to the web: "no spec, no code", keep every scenario heading, carry known gaps,
stage explicit paths, build in Release, archive after merge, stop instead of guessing in a headless run. The team's
other WPF repos (on GitLab) start from nothing. Writing their agent instructions by hand means re-learning the same
traps, one retry at a time.

## What Changes

- New script `scripts/New-WpfMigrationAgentsMd.ps1` (PowerShell 7.2+, Windows and Linux). Given the path of a WPF
  repo, it writes two files there:
  - `AGENTS.md`, under 150 lines, in the sections of the reference template
    (<https://github.com/RyanAlberts/best-of-Agent-Harnesses/blob/main/templates/agents-md/AGENTS.md>): Project,
    Commands, Layout, Conventions, Boundaries, More detail;
  - `docs/wpf-web-migration.md`, the playbook linked from `AGENTS.md`: the iteration and its gates, writing the
    delta, stop conditions, a decision log, lessons as "Trap -> Rule" tables, and stacked merge requests.
- The script fills what it can discover from the repo: solution files, WPF projects (`UseWPF`), target framework,
  test projects and framework, XAML windows and user controls, view models, validation folders, generated files,
  whether an `openspec/` root exists, and the default branch. Anything else stays a `<...>` placeholder.
- Parameters, decided with the user on 2026-12-06:
  - `-Path <repo>` (required), `-OutDir <dir>` (default: `-Path`), `-Force`;
  - `-WebStack BlazorMudBlazor | Blazor | Other`, default `BlazorMudBlazor`. It selects which stack lessons go into
    the playbook;
  - GitLab only: merge requests, `glab`, `.gitlab-ci.yml`, a Windows runner for the WPF build. No GitHub variant.
- The script refuses to overwrite either file unless `-Force` is given.
- `AGENTS.md` of this repo gets one line under Commands that names the script.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The script is process tooling: no requirement of the WPF app or the web app changes, and no D1 to D5 decision
is involved. `.openspec.yaml` sets `skip_specs: true`.

## Impact

- **Users and apps**: none. No code in `WPF/ExpenseItDemo`, `re-write/` or the test projects changes.
- **Files**: `scripts/New-WpfMigrationAgentsMd.ps1` (new), `AGENTS.md` (one line).
- **Tooling**: the script needs PowerShell 7 (`pwsh`), which this machine and the devcontainer don't have. Installing
  it is an "ask first" step (task 1.1). No NuGet or npm package is added; there are no Pester tests (Pester would be a
  new dependency), the tasks verify by running the script.
- **Out of scope**:
  - GitHub output, and output for agents' own config files (`.claude/`, `.github/copilot-instructions.md`, skills).
  - Generating OpenSpec specs, `system.md`, coverage matrices or a migration skill for the target repo.
  - Changing this repo's own `AGENTS.md` beyond the one line, or `docs/blazor-migration-loop.md`.
  - Adding pwsh to `.devcontainer` unless the user approves it in task 1.1.
  - CI for the script.
