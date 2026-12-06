# Run report: Blazor entry screen (first three changes)

What the agent did, with which tools, and what it cost, for the first run of the loop in
`docs/blazor-migration-loop.md`. Use it as the baseline when you automate the remaining capabilities.

## Outcome

| # | Change | PR | Base | Capabilities | Web tests | Migrated scenarios (auto / manual / WPF only) |
|---|---|---|---|---|---|---|
| 1 | `add-blazor-web-shell` | [#1](https://github.com/dertnius/OpenspecV1/pull/1) | `blazor-rewrite` | `application-shell` | 9 | 15 (6 / 2 / 7) |
| 2 | `migrate-employee-profile-to-blazor-web` | [#2](https://github.com/dertnius/OpenspecV1/pull/2) | #1 | `employee-profile`, `input-validation` | 29 | 34 (26 / 0 / 8) |
| 3 | `migrate-employee-directory-to-blazor-web` | [#3](https://github.com/dertnius/OpenspecV1/pull/3) | #2 | `employee-directory` | 35 | 40 (32 / 0 / 8) |

After change 3: WPF 68 tests passed, web 35 tests passed (16 unit, 16 e2e, 2 support, 1 coverage gate), all four
OpenSpec validations strict-clean, both builds `-warnaserror` clean, 33 evidence screenshots committed.
Diff against `blazor-rewrite`: 74 files, +2604 / -14 lines (evidence PNGs included).

Bugs the tests found and fixed during the run: the Help menu stayed open behind the About message.

## Tools used

Counts are for the implementation run, from the go-ahead to the third PR, counted from the session transcript.
They are approximate to within a few calls.

| Tool | Calls | Used for |
|---|---|---|
| Bash (Git Bash) | ~90 | `openspec`, `dotnet` (new, add package, build, test), `git`, `gh pr create`, wiki clone and push, small file edits with heredocs and `node` |
| Edit | ~24 | Edits to existing files (`AGENTS.md`, WPF coverage gate, docs, wiki) |
| Write | ~14 | Change artifacts, docs, skill, wiki page |
| Read | ~18 | Files before editing, and 8 evidence screenshots to check that they show the outcome |
| PowerShell | 1 | Identify the process that locked `bin/Debug` (it was the user's `dotnet run`, left running) |
| AskUserQuestion | 1 | Test tooling (FlaUI vs bUnit + Playwright), PR layout, the disabled Create button |
| Subagents, web search, MCP servers | 0 | Not needed: the MudBlazor and bUnit APIs were read from the packages' XML docs |

External systems touched: GitHub (3 branches pushed, 3 PRs, 3 wiki commits), nuget.org (MudBlazor 9.14.0,
bunit 2.15.2, Microsoft.Playwright 1.65.2), the Playwright CDN (Chromium, once per machine).

## Time

From scaffolding the first change (13:44) to the second PR (14:01), about 17 minutes of wall-clock time.
The third change took about 10 more minutes. Test runs: WPF about 2 s, web about 13 s (the e2e tests start the app once).

## Cost and tokens

The agent cannot read its own token counter, so this report has no exact figure. Get it as follows:

- **This session**: type `/cost` in Claude Code. It shows input, output and cache tokens and the cost in USD.
- **Unattended runs**: run each iteration headless with `claude -p "/migrate-capability-to-blazor next" --output-format json`.
  The JSON result has `total_cost_usd`, `usage.input_tokens`, `usage.output_tokens`,
  `usage.cache_read_input_tokens`, `usage.cache_creation_input_tokens`, `num_turns` and `duration_ms`.
  Record them in the wiki row next to the PR.

Rough estimate for planning only, not a measurement: about 140 tool calls, each re-sending the conversation
(which grew to roughly 150-200k tokens). That is on the order of 10-20 million input tokens, almost all prompt-cache
reads, and a few hundred thousand output tokens. Cache reads are billed at a fraction of normal input, so cache reads
dominate the count but not necessarily the bill. Check `/cost` before you budget the remaining six capabilities.

## Where the run lost time

Each item cost one or more retries. They are now rules in the loop document ("Lessons") and in the skill:

- Six harness or locator issues while learning MudBlazor 9 under Playwright and bUnit (tooltip role, menu close,
  async disposal, error markup, a relative `EVIDENCE_DIR`, the screenshot mode).
- Two commits swept in files that didn't belong (generated `Resources.Designer.cs`, local `.vscode/`). Each was
  undone in a follow-up commit, because history is never rewritten.
- One locked build output, because the app was running locally. Fixed by building and testing in Release.

## Recommendations for the remaining capabilities

1. Review and merge the three PRs first (oldest first), then archive the changes in the same order, so the loop
   starts from specs that already contain the web scenarios.
2. Settle the decisions the loop can't make: the web shortcut for Create (Ctrl+Shift+C is taken by browsers),
   access keys for `ui-accessibility`, and whether to keep `edit-box-control`.
3. Approve a permission allowlist (see the loop document) so `/loop /migrate-capability-to-blazor next` runs without prompts.
4. Run one iteration headless with `--output-format json` to measure the real cost per capability, then decide on the
   loop.
