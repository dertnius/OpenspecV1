# Proposal

## Why

`New-WpfMigrationAgentsMd.ps1` gives a WPF repo its `AGENTS.md` and playbook. That `AGENTS.md` links a
`<docs/system.md>` that nothing produces. In this repo `WPF/system.md` was written by an agent at baseline. The vally
eval in `WPF/evals/main-window/` showed that its value is in the behavior (seed data, what a shortcut opens, which
value is kept on invalid input), and a file scan can't produce that. An agent alone produces that prose, but it can
silently skip a window or invent a fact, and the result can't be diffed. Strategy C, chosen by the user after
`/openspec-explore` on 2026-12-06, splits the work: a script records the facts, an agent writes the behavior against a
checklist, and a generated eval checks the result.

## What Changes

- New script `scripts/New-WpfSystemMd.ps1` (PowerShell 7.2+, Windows and Linux, one self-contained file). Given the
  path of a WPF repo, it scans it read-only and writes:
  - `docs/wpf-inventory.json`: the facts: projects and references, startup window, views, which view opens which
    (modal or not), routed commands and key gestures, menu items, access keys per view, validation rules and where
    they are used, data providers and inline seed data, model and view-model classes, persistence calls, and gap
    hints (duplicate access keys, referenced but unused projects, empty event handlers, unanchored validation regexes,
    `TODO`/`HACK`/`FIXME`). Each fact carries `file:line` evidence.
  - `docs/system.md`: a skeleton in the section order of `WPF/system.md` (naming convention, solution layout, capability
    map, capabilities, gaps, next steps). Facts are filled in, an ASCII layout diagram is drawn from the navigation
    graph, and one candidate capability is listed per discovered unit. Behavior that needs reading the code is left as
    `<!-- FILL: ... -->` holes.
  - `docs/system-md-fill.md`: agent-neutral instructions for the fill step (Claude Code or GitHub Copilot CLI: "follow
    docs/system-md-fill.md"). The agent fills each hole and cites `file:line`. It doesn't change filled facts. It
    accounts for every inventory item in the capability map, and moves anything it couldn't verify to "Unverified".
  - With `-Eval`: `evals/system-md/eval.yaml`, vally stimuli with expected answers taken from the inventory (startup
    window, what a key gesture runs, which views are modal, validation rule names, duplicate access keys). They check
    that the filled `system.md` alone answers them.
- Parameters: `-Path <repo>` (required), `-OutDir <dir>` (default `-Path`), `-Eval`, `-Force`. Exit 0 on success,
  1 when an output exists and `-Force` isn't given, 2 for a missing path or no WPF project. Same conventions as
  `New-WpfMigrationAgentsMd.ps1`: UTF-8 without BOM, LF, the same output bytes on every OS, never runs `dotnet`.
- `AGENTS.md` of this repo gets one line under Commands that names the script.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The script is process tooling. No requirement of the WPF app or the web app changes, and no D1 to D5 decision
is involved. `.openspec.yaml` sets `skip_specs: true`.

## Impact

- **Users and apps**: none. No code in `WPF/ExpenseItDemo`, `re-write/` or the test projects changes.
- **Files**: `scripts/New-WpfSystemMd.ps1` (new), `AGENTS.md` (one line). `WPF/system.md` stays as it is. It is the
  ground truth the script's output is checked against, and the script never writes into this repo's tree except a
  scratch `-OutDir`.
- **Tooling**: `pwsh` 7.2+ (already installed, 7.7.0). No NuGet or npm package, no Roslyn, no Pester. XAML is read
  with the .NET XML parser and C# with regular expressions. vally is needed only to run the generated eval, not to
  generate it.
- **Out of scope**:
  - Running the fill step or the eval inside the script. The script never calls an agent or a model.
  - Generating OpenSpec specs, scenario-coverage files or tests for the target repo.
  - Changing `New-WpfMigrationAgentsMd.ps1`, for example to link a real `docs/system.md`. That's a possible follow-up.
  - Agent config files in the target repo (`.claude/`, `.github/`, skills).
  - Regenerating or changing `WPF/system.md` of this repo.
  - Semantic C# analysis: bindings to view-model logic, command handler bodies, data flow.
