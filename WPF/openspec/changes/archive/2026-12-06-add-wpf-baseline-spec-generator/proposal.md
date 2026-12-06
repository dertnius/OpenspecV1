# Proposal

## Why

A target WPF repo now gets `AGENTS.md` and a playbook from `New-WpfMigrationAgentsMd.ps1`, and a filled
`docs/system.md` with `docs/wpf-inventory.json` from `New-WpfSystemMd.ps1`. Step 1 of the playbook's "Before the
first migration" is baseline specs, and nothing supports it. That step is the largest. ExpenseIt's baseline has 9
capabilities, 50 requirements and 77 scenarios. The EarTrumpet test produced 13 capabilities and 13 gaps. Everything
after it builds on the specs: the characterization tests, the coverage gates, every migration delta. The user decided on
2026-12-06 (explore session) that an agent writes the specs. This change gives that agent a scaffold to fill, rules to
follow, and a check that tells it, and the reviewer, when the draft is complete.

## What Changes

- New script `scripts/New-WpfBaselineSpecs.ps1` (PowerShell 7.2+, one self-contained file, the same conventions as the
  two existing generators). It has two modes.
  - **Draft** (`-Path <repo>`): reads the filled `docs/system.md` and `docs/wpf-inventory.json`. It refuses if a
    `FILL:` hole is left or the inventory is missing. It creates an OpenSpec change `add-baseline-specs` through
    `openspec new change` (never by hand) and writes into it:
    - `proposal.md` and `tasks.md` for the baseline;
    - one `specs/<capability>/spec.md` per capability in the `system.md` capability map, with `## ADDED
      Requirements`, `<!-- FILL: ... -->` holes, and that capability's `system.md` notes as reference comments.
    It also writes three files to the target repo:
    - `docs/spec-trace.md`: one row per inventory item (views, commands, menu items, validation rules, data
      providers, duplicate access keys, gap hints) and per `system.md` gap. Each row is pre-assigned to a capability
      when its evidence file is among that capability's sources, and leaves requirement and scenario for the agent.
    - `docs/spec-drafting.md`: the agent's definition (below), readable by any agent.
    - `.github/agents/spec-drafter.agent.md`: the same agent as a GitHub Copilot custom agent. VS Code, Copilot CLI
      (`copilot --agent spec-drafter`) and the Copilot coding agent all read this location.
  - **Check** (`-Path <repo> -Check`): the gate the agent runs until it passes, and the reviewer runs once. It checks:
    - no `FILL:` is left in the change's specs or the trace;
    - every inventory item and every gap has a trace row naming a capability, a requirement and a scenario that exist
      in the drafted specs;
    - every capability in the map has a spec, and every requirement has a scenario;
    - no implementation names appear in the specs: view, command, rule and model class names from the inventory,
      `.xaml` and `.cs` file names, XAML element names;
    - `openspec validate add-baseline-specs --strict` passes.

    It prints a list of failures and exits 3 when any check fails.
- **The agent** ("spec drafter") has two entry points with one source of rules:
  - `docs/spec-drafting.md`: any agent (Claude Code, Copilot, others) runs it with "follow docs/spec-drafting.md";
  - the Copilot custom agent `.github/agents/spec-drafter.agent.md` (user's request, 2026-12-06), with `description`
    and `tools: [read, edit, search, execute]`. Its body states the role, the loop and the "Never" list, and sends the
    agent to `docs/spec-drafting.md` for the full rules.

  The agent itself:
  - **Role:** turn the overview into a behavior contract for today's WPF app, gaps included. It never fixes or
    improves behavior.
  - **Inputs:** `docs/system.md`, `docs/wpf-inventory.json`, `docs/spec-trace.md`, the source files named as
    evidence, and the change scaffold.
  - **Rules:**
    - SHALL or MUST in every requirement, and at least one GIVEN/WHEN/THEN scenario each;
    - exact values (seed data, messages, sizes, keys);
    - behavior only, with no class, file or XAML names;
    - a gap is written as today's behavior;
    - scenario headings are unique and stable, because tests match them by name;
    - one capability per spec, in the `system.md` map's order;
    - anything the code doesn't settle becomes an open question in the change's `proposal.md`, not a guessed scenario.
  - **Loop:** draft one capability, fill its trace rows, run `-Check`, and fix what it reports. Repeat until it exits 0.
  - **Done:** `-Check` exits 0. Then the agent stops: a person reviews the change, and archiving it creates the main
    specs.
  - **Never:** archive the change, write tests or code, change `system.md` facts silently (it adds to the
    "Inventory corrections" list instead), or run the app.
- Exit codes: 0 done; 1 refused to overwrite (`-Force`); 2 bad input (no OpenSpec root, `system.md` still has holes,
  no inventory, `openspec` not on PATH); 3 check failed.
- `AGENTS.md` of this repo gets one line under Commands. The playbook template in `New-WpfMigrationAgentsMd.ps1` is
  not changed; its step 1 already says what the specs must look like.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The script and the agent definition are process tooling. No requirement of the WPF app or the web app changes,
and no D1 to D5 decision is involved. `.openspec.yaml` sets `skip_specs: true`.

## Impact

- **Users and apps**: none. No code in `WPF/ExpenseItDemo`, `re-write/` or the test projects changes, and this repo's
  own specs are not regenerated.
- **Files**: `scripts/New-WpfBaselineSpecs.ps1` (new), `AGENTS.md` (one line).
- **Tooling**: `pwsh` 7.2+, and the `openspec` CLI in the target repo (already a precondition of the playbook). No NuGet
  or npm package. The self-test runs the Copilot agent with the GitHub Copilot CLI, which is already installed here
  (1.0.121).
- **Cost**: the drafting agent reads the whole app. In the self-test the token cost of each run is recorded, as for
  the `system.md` fill step.
- **Out of scope**:
  - Characterization tests, coverage gates, the web shell, decisions (playbook steps 2 to 6).
  - Archiving the baseline change in the target repo: a person reviews and archives it.
  - Agent config files other than the Copilot agent: no `.claude/agents/`, no skills, no
    `.github/copilot-instructions.md`. The portable `docs/spec-drafting.md` covers the other agents.
  - `copilot-setup-steps.yml` for the Copilot coding agent. The cloud agent needs `pwsh` and `openspec` to run
    `-Check`; the PR names this as a setup step for the target repo.
  - Changing `New-WpfSystemMd.ps1` or `New-WpfMigrationAgentsMd.ps1`.
  - Specs for repos that already have an OpenSpec baseline: the script refuses when `openspec/specs/` is not empty,
    unless `-Force`.
