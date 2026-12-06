# Tasks

Scratch work goes to `<scratchpad>/specgen/<run>`, never into this repo's tree. Run the script with
`pwsh -NoProfile -File scripts/New-WpfBaselineSpecs.ps1` from the repo root.

**Fixture `fx-expenseit`**, built in scratch by task 1.2:
- a copy of `WPF/ExpenseItDemo/` (source only, without `bin/` and `obj/`);
- `docs/system.md`, copied from `WPF/system.md`;
- `docs/wpf-inventory.json`, from `New-WpfSystemMd.ps1 -Path <fixture>`;
- an OpenSpec root from `openspec init --tools none --no-animation`.

It has no specs, no tests and no evals.

## 1. Branch, skeleton and fixture

- [x] 1.1 Commit this change folder on the branch `add-wpf-baseline-spec-generator`, which was created from
  `blazor-rewrite`.
  Verify: `git branch --show-current` prints `add-wpf-baseline-spec-generator`; `git log -1 --stat` lists only files
  under `WPF/openspec/changes/add-wpf-baseline-spec-generator/`.
- [x] 1.2 Create `scripts/New-WpfBaselineSpecs.ps1`, with:
  - comment-based help and `#Requires -Version 7.2`;
  - the parameters `-Path` (mandatory), `-Change` (default `add-baseline-specs`), `-Check` and `-Force`;
  - the helpers copied from `New-WpfSystemMd.ps1`, with a comment naming the source (design decision 7);
  - input checks that exit 2: no OpenSpec root, `openspec` not on PATH, no `docs/wpf-inventory.json` or wrong
    `schemaVersion`, `docs/system.md` missing or still holding `FILL:`.

  Build the fixture `fx-expenseit`.
  Verify:
  - `-?` shows the help;
  - each input check exits 2 with a message that names the problem (one scratch copy per case);
  - `openspec init --tools none --no-animation` runs without a prompt in the fixture.

## 2. Draft mode

- [x] 2.1 Parse `system.md` (design decision 2): the capability map, the per-capability bullets and the gaps.
  Struck-through rows and gaps are skipped. A `(candidate)` mark, or a line it can't parse, exits 2 and names the
  line.
  Verify: on `fx-expenseit` the parser lists 9 capabilities, without `edit-box-control`, and the open gaps from
  `WPF/system.md` (2, 3, 4, 5, 6, 7, 8 and 10). A copy with `(candidate)` left in the map exits 2.
- [x] 2.2 Create the change through `openspec new change <-Change>` and write `proposal.md`, `tasks.md` and one
  skeleton `specs/<cap>/spec.md` per capability (design decision 4).
  Verify: on `fx-expenseit`:
  - `openspec status --change add-baseline-specs` shows proposal, specs and tasks as done;
  - there are 9 spec files;
  - each has `## ADDED Requirements` and at least one `FILL`;
  - the change folder has `.openspec.yaml`, written by the CLI.
- [x] 2.3 Write `docs/spec-trace.md` with the stable item keys and the capability pre-assignment of design
  decision 3.
  Verify: on `fx-expenseit`:
  - the trace has a row for each of the 3 views, the 3 commands, the 3 menu items, the 2 rules, the 3 data providers,
    `accesskey:CreateExpenseReportDialogBox/Alt+C`, the 2 hints and the 8 gaps;
  - `rule:EmailValidationRule` is pre-assigned to `input-validation`;
  - rows without a single matching source show `FILL`.
- [x] 2.4 Write `docs/spec-drafting.md` with the sections of design decision 6.
  Verify: the file names `-Check`, `docs/spec-trace.md`, `SHALL`, `GIVEN`, "Open questions", "Inventory corrections",
  the size guidance, and the "Never" list. It contains no `ExpenseIt`.
- [x] 2.5 Write `.github/agents/spec-drafter.agent.md` (design decision 6b). Generate its body and
  `docs/spec-drafting.md` from the same rule text in the script.
  Verify:
  - the frontmatter parses as YAML, with `name: spec-drafter`, a non-empty `description` and
    `tools: ["read", "edit", "search", "execute"]`;
  - the body is under 8,000 characters, names `docs/spec-drafting.md`, the `-Check` command line and the "Never"
    list, and mentions `pwsh` and `openspec` as cloud setup;
  - every rule line of the body also appears in `docs/spec-drafting.md`;
  - in the fixture, the Copilot CLI starts the agent: `copilot --agent spec-drafter -p "Reply with only your agent
    name."` does not report an unknown agent.
- [x] 2.6 Refuse to overwrite: exit 1 and write nothing when the change, either docs file or the agent file exists, or when
  `openspec/specs/` is not empty, unless `-Force`. With `-Force`, keep trace answers by item key, and re-create only
  spec files that still hold `FILL`.
  Verify:
  - a second run exits 1, and every hash is unchanged;
  - fill one trace cell and one spec by hand, then run with `-Force`: both edits survive, and the other files are
    re-created;
  - two runs into fresh fixtures give identical bytes, with no BOM and no `\r`.

## 3. Check mode

- [x] 3.1 Implement `-Check` with the checks of design decision 5. Exit 0 when all pass, 3 otherwise, and print one
  line per failure.
  Verify: on the fresh skeleton of `fx-expenseit`, `-Check` exits 3 and lists the FILL holes and the unfilled trace
  rows. (`openspec validate` passes on the skeleton, because its placeholder requirement is well formed; a draft that
  breaks the format fails it.)
  On hand-made scratch variants:
  - a trace row naming a missing scenario fails with that heading;
  - a requirement containing `MainWindow` fails the name lint;
  - an `n/a` row without a note fails;
  - an `n/a` row with a note passes and is listed as "not specified";
  - a requirement without SHALL fails through `openspec validate`, with its output indented under the failure.

## 4. The agent, end to end

- [x] 4.1 Run the Copilot agent blind on `fx-expenseit`. From the fixture folder, run
  `copilot --agent spec-drafter -p "<draft the baseline specs>"` non-interactively. Allow only file reads, file edits
  and `pwsh`/`openspec` commands, with git and `dotnet` denied; the exact `--allow-tool`/`--deny-tool` flags are
  checked against `copilot --help` first. The fixture holds no specs, tests or evals of this repo, so the run is
  blind.
  Verify: `-Check` exits 0, and `openspec validate add-baseline-specs --strict` passes. Record the following for the
  PR: requirement count, scenario count, open questions, model, duration, and the premium requests or tokens Copilot
  reports. If the run stops early, resume it with the same command, because the loop works per capability. If it
  can't finish, the task stays open and the PR says why.
- [ ] 4.2 Compare the blind draft with the hand-written specs in `WPF/openspec/specs/`, using a separate Claude
  reviewer subagent that is given both sets and no conclusion. (Copilot chose `claude-sonnet-5.5` for the draft, so the
  reviewer is a different model, Opus 5.5, but the same family.) For each hand-written requirement it gives covered, partly or
  missing. For each drafted scenario it gives correct, wrong or unverifiable. It also lists the gaps that were kept as
  today's behavior.
  Verify: `<scratchpad>/specgen/compare.md` exists, with the per-capability recall and a list of wrong scenarios. Any
  rule change it suggests for `spec-drafting.md` is applied and re-checked with `-Check` on the same draft, or listed
  in the PR as not applied, with the reason.
- [x] 4.3 Run the draft step on a second, public repo: EarTrumpet. Regenerate its filled `system.md` if the
  scratchpad lost it (`New-WpfSystemMd.ps1` and a fill agent). Run the draft and `-Check` only, without the drafting
  agent, to limit cost.
  Verify: the draft exits 0 with one skeleton per capability; `-Check` exits 3 and lists only FILL and trace items,
  with no parse errors.

## 5. Docs, gates and PR

- [x] 5.1 Add one line under Commands in `AGENTS.md` that names `scripts/New-WpfBaselineSpecs.ps1`, its two modes,
  and the agent (`docs/spec-drafting.md`, or `copilot --agent spec-drafter`).
  Verify: `Select-String -Path AGENTS.md -Pattern New-WpfBaselineSpecs` finds one line.
- [ ] 5.2 Run the gates:
  - `openspec validate add-wpf-baseline-spec-generator --strict` and `openspec validate --specs --strict`;
  - the WPF build and tests;
  - the web build and tests (Release).

  Scenario-coverage rows: none, because `skip_specs` adds no scenario. Evidence, attached to the PR as collapsed
  blocks and not committed:
  - the `compare.md` from 4.2;
  - the 4.1 numbers;
  - one drafted spec.

  Verify: all green, with test counts unchanged from `blazor-rewrite`.
- [ ] 5.3 Stage explicit paths, commit, push with `git push -u origin add-wpf-baseline-spec-generator`, and open the
  PR against `blazor-rewrite`. The body links the change folder and lists the manual checks: the Linux run, and a
  person reading the drafted specs.
  Verify: the PR is open with base `blazor-rewrite`.

## Workflow follow-up

- After merge: archive this change on a branch cut from the updated `blazor-rewrite`, so a rebase merge works. Then
  update the wiki row.
- Possible follow-up change: a test-harness template for playbook step 2 (characterization tests).
