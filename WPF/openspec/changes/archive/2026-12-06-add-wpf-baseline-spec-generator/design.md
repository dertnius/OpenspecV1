# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- The inputs come from `New-WpfSystemMd.ps1`:
  - `docs/wpf-inventory.json` (`schemaVersion` 1): views, navigation, commands, menus, access keys, validation
    rules, data providers, model classes, persistence and gap hints, each with `file` and `line`.
  - `docs/system.md` after the fill step:
    - a capability map table `| # | Capability ID | Summary | Main sources |` with IDs in backticks;
    - one `### N. \`id\`` section per capability;
    - a numbered "Gaps and inconsistencies" list;
    - optionally an "Inventory corrections" list.
  - ExpenseIt's hand-written `WPF/system.md` has the same shape. It also has struck-through rows (`~~id~~`) for
    retired capabilities and resolved gaps.
- ExpenseIt's baseline is the reference for what a good result looks like: 9 specs, 50 requirements, 77 scenarios.
  Each `## Purpose` names the sources. Requirements and scenarios describe behavior only. A gap is written as today's
  behavior ("Removing an item does not refresh the total") with no gap marker in the spec. The `Gap=true` test trait
  and `system.md` track it.
- The OpenSpec CLI (2.3.0 here) creates a change with `openspec new change <name>`, which writes `.openspec.yaml`. A
  change with `## ADDED Requirements` deltas becomes main specs when it is archived.
- AGENTS.md rules that bind the output: every requirement uses SHALL/MUST with at least one `#### Scenario:` with
  GIVEN/WHEN/THEN; specs describe behavior only, with no XAML, layout, colors or class names; capability IDs are
  kebab-case noun phrases.
- No known gap from `WPF/system.md` is carried or changed: no app behavior changes. The agent's rules carry the gap
  policy to the target repo: keep every gap as today's behavior.

## Goals / Non-Goals

**Goals:**
- The agent always knows what is left to do: holes in the specs, empty trace cells, and `-Check` failures.
- Completeness can be checked mechanically: every inventory item and every gap traces to a scenario that exists.
- The baseline goes through review as an OpenSpec change. It is never written straight into `openspec/specs/`.
- The agent has one set of rules and two entry points: a portable Markdown file for any agent, and a GitHub Copilot
  custom agent.

**Non-Goals:**
- Checking that a scenario is *true*. `-Check` proves coverage and form. Correctness comes from the agent's reading of
  the code, the reviewer, and later the characterization tests that run each scenario.
- Generating requirement text in the script. The script never guesses behavior.

## Decisions

### 1. Scaffold, agent, check: the same split as `system.md`

```
  pwsh New-WpfBaselineSpecs.ps1 -Path <repo>            (draft, deterministic)
        |   reads docs/system.md (no FILL left) + docs/wpf-inventory.json
        |   runs  openspec new change add-baseline-specs
        +--> openspec/changes/add-baseline-specs/proposal.md, tasks.md
        +--> openspec/changes/add-baseline-specs/specs/<cap>/spec.md   (FILL holes)
        +--> docs/spec-trace.md                                        (item -> cap -> req -> scenario)
        +--> docs/spec-drafting.md                                     (the agent: full rules)
        +--> .github/agents/spec-drafter.agent.md                      (the agent: Copilot entry point)
                     |
                     v
  agent: "follow docs/spec-drafting.md"   or   copilot --agent spec-drafter / VS Code agent picker
        loop: draft one capability -> fill its trace rows -> pwsh ... -Check -> fix
                     |
                     v  -Check exits 0
  person: review the change MR -> merge -> openspec archive add-baseline-specs -> openspec/specs/*
```

- Alternative: write `openspec/specs/<cap>/spec.md` directly, as ExpenseIt's baseline commit did. Rejected: it skips
  the change review, and "no spec, no code" needs a reviewed contract.
- Alternative: an agent with no scaffold. Rejected: the `system.md` test showed that the inventory checklist and
  visible holes stop an agent from silently skipping a window.
- Alternative: only the portable Markdown file. Rejected by the user: the target teams use GitHub Copilot, so the
  agent must also be a Copilot custom agent (decision 6b).
- Alternative: a Claude Code subagent (`.claude/agents/spec-drafter.md`) as well. Not done: nobody asked for it, and
  Claude Code reads `docs/spec-drafting.md` through "follow ...". VS Code would also pick up `.claude/agents/`, which
  would list the agent twice.

### 2. Reading `system.md`

- Capability map: table rows whose second cell holds a backticked kebab-case ID. A struck-through row (`~~`) is
  skipped. A leftover `(candidate)` mark is an error (exit 2), because it means the fill step isn't finished. Main
  sources are the backticked paths in the fourth cell.
- Per-capability notes: the bullets under `### N. \`id\``, copied into the spec skeleton as a reference comment.
- Gaps: numbered items under the "Gaps" heading. Struck-through items are skipped.
- Any `FILL:` left in `system.md` is exit 2, with the line number.
- Parse failures name the line and exit 2. The script never guesses a capability.

### 3. The trace file is the checklist

`docs/spec-trace.md` is one Markdown table:

`| Item | Evidence | Capability | Requirement | Scenario | Note |`

- **Item keys** are stable, so a re-run with `-Force` keeps the agent's answers for the same keys:
  - `view:<name>`, `command:<name>`, `menu:<view>/<path>`, `rule:<name>`, `data:<key>`;
  - `accesskey:<view>/Alt+<key>` (duplicates only);
  - `hint:<kind>:<file>:<line>`, `gap:<n>` (the `system.md` gap number).
- **Capability is pre-filled** only when the item's evidence file appears in exactly one capability's sources.
  Otherwise it is `FILL`, and when several capabilities list the file, Note names them as candidates. The first plan,
  "first in map order wins", sent every `App.xaml` data provider to `application-shell` in the self-test. The drafter
  followed that hint and left `employee-directory` without its data (task 4.2).
- **Requirement and Scenario** hold the exact heading text from the drafted spec.
- **`n/a`** in Requirement is allowed only with a non-empty Note (for example "developer tool, not migrated").
  `-Check` reports these rows as "not specified" without failing, so the reviewer sees each one.

### 4. Spec skeletons

Each `specs/<cap>/spec.md` has:
- `## ADDED Requirements`;
- a FILL hole for the requirements, listing the trace items assigned to the capability and their evidence;
- the capability's `system.md` bullets inside an HTML comment as reference;
- one placeholder `### Requirement:` block with a `#### Scenario:`, so the structure shows.

The placeholder carries a FILL marker, so `-Check` fails until it is replaced. Purpose text for the main spec comes
from the change's `proposal.md` at archive time, so no Purpose section is written in the delta.

### 5. What `-Check` verifies

| Check | Failure message names |
|---|---|
| no `FILL` in the change's `specs/**` or in `docs/spec-trace.md` | file and line |
| every inventory item and every gap has a trace row | the missing key |
| every row's Capability exists, and its Requirement and Scenario headings exist in that capability's delta | the row and the missing heading |
| every capability in the map has a delta with at least one requirement | the capability |
| no implementation names in requirement or scenario text: inventory class names with two or more capitals (views, view models, models, rules), `*.xaml`, `*.cs` | spec, line and name |
| `openspec validate <change> --strict` | its output |

Commands and menu text are not linted, because they are user-facing words ("Exit"). Exit 3 on any failure. The list is
printed so the agent can work through it.

### 6. The agent definition (`docs/spec-drafting.md`)

Its sections:

- **Role:** describe the WPF app as it is today, gaps included. Never fix or improve behavior.
- **Inputs:** listed in reading order: `system.md`, the inventory, the trace, then the evidence files.
- **Rules:**
  - SHALL or MUST in every requirement, and at least one GIVEN/WHEN/THEN scenario each;
  - exact values;
  - behavior only, with no class, file or XAML names;
  - a gap is written as today's behavior, with no fix and no marker;
  - scenario headings are unique within a spec and stable, because tests match them;
  - one capability per spec;
  - what the code doesn't settle goes to "Open questions" in the change's `proposal.md`;
  - replace personal data in seed values with placeholders;
  - added after the self-test review (task 4.2):
    - user-visible text goes in double quotes, and `-Check` doesn't lint quoted text;
    - a requirement goes in the capability whose `system.md` section describes it;
    - for shared data, the spec states how each view reacts to add, remove, edit and sort;
    - for each editable field, what it accepts and what a rejection leaves stored;
    - every testable SHALL clause has a scenario;
    - a documented framework default may be specified; behavior that depends on handler order or rendering may not;
    - a key that depends on a mode (editing or navigating) names the mode;
    - "every" or "all" lists the elements;
    - fictional sample data stays verbatim, and only real people's data is replaced;
    - the loop ticks the capability's task in the baseline `tasks.md`.
- **Loop:** per capability, draft, fill the trace rows, run `-Check`, fix. Commit when `-Check` exits 0.
- **Size:** aim for 3 to 8 requirements per capability and 1 to 3 scenarios per requirement. ExpenseIt averages 5.5
  and 1.5.
- **Never:** archive, write tests or code, run the app, edit `system.md` facts. A wrong fact goes to its "Inventory
  corrections" list.

### 6b. The Copilot custom agent (`.github/agents/spec-drafter.agent.md`)

GitHub's documented format, read on 2026-12-06 from docs.github.com ("Custom agents configuration") and VS Code's
custom-agents page: `.github/agents/<name>.agent.md` in the repository is read by VS Code, the Copilot CLI and the
Copilot coding agent. YAML frontmatter, then the prompt as the body. Only `description` is required. Tool aliases
include `read`, `edit`, `search` and `execute`. The cloud agent limits the body to 30,000 characters.

```markdown
---
name: spec-drafter
description: Drafts OpenSpec baseline specs for this WPF app from docs/system.md and docs/wpf-inventory.json, until New-WpfBaselineSpecs.ps1 -Check passes. Describes today's behavior, gaps included; never fixes, tests or archives.
tools: ["read", "edit", "search", "execute"]
---
```

- **Body:** role, inputs, the per-capability loop with the exact `-Check` command line, the done condition and the
  "Never" list. Then one line: "The full rules are in `docs/spec-drafting.md`; read it first." Both files are
  generated from the same rule text in the script, so they can't drift. The body stays under 8,000 characters, well
  inside the 30,000 limit.
- **Tools:** `execute` is needed for `-Check` and `openspec validate`. `web` and `agent` are left out: the agent reads
  only the repo. Unrecognized tool names are ignored by Copilot, so the list is safe across surfaces.
- **No `model` and no `target`:** the agent works in every Copilot surface, and the team picks the model.
- **The cloud coding agent** runs on Linux and needs `pwsh` and `openspec` in its environment
  (`copilot-setup-steps.yml`). That is a setup step for the target repo, named in the agent body and the PR. It is
  not generated here.
- **Existing files:** the file is covered by the same overwrite rule as the other outputs (exit 1 unless `-Force`).

### 7. One file, copied helpers

The file walk, ordinal sort, writer (UTF-8 without BOM, LF) and OpenSpec-root lookup are copied from the earlier
generators, with a comment that names the source. The script reads only `docs/`, the inventory, and the files it
writes. It calls `openspec new change` and `openspec validate`, and never `dotnet`.

## Risks / Trade-offs

- [The agent writes plausible but wrong behavior] -> `-Check` can't see it. Mitigations: the "open questions, not
  guesses" rule, the reviewer, and the self-test. That test drafts ExpenseIt blind and compares the draft with the
  hand-written specs, so the PR shows how close a blind draft gets.
- [A large app makes a large, costly run] -> The loop is per capability, so a run can stop and resume. The self-test
  records tokens and cost.
- [Hand-edited `system.md` drifts from the expected shape] -> The parser is tolerant (strikethrough, extra columns)
  and exits 2 naming the line it couldn't read. It never guesses.
- [Name lint gives false positives, for example a class named like a domain word] -> Only names with two or more
  capitals are linted, and the list is printed with the line, so a reviewer can judge.
- [Copilot's agent format changes, or a surface ignores a field] -> Only the stable, documented fields are used
  (`name`, `description`, `tools`). The self-test loads the file in the Copilot CLI (`copilot --agent spec-drafter`).
- [The Copilot run needs broad tool permissions headless] -> The self-test runs it only in a scratch fixture, with
  its tools limited to reading, editing and running `pwsh` (design of the 4.1 task). It never runs in this repo.
- [Re-running drafts over the agent's work] -> Refuses unless `-Force`. With `-Force`, trace answers are kept by item
  key, and spec files are only re-created when they still hold a FILL marker.
