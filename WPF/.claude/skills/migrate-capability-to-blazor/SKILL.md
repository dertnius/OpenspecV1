---
name: migrate-capability-to-blazor
description: Migrate one WPF capability to the Blazor web app in re-write/ end to end - OpenSpec change, MudBlazor implementation, bUnit and Playwright tests, evidence, stacked branch, PR and wiki row. Use when the user asks to migrate a capability to Blazor, or runs it in a /loop with "next".
---

Migrate one capability. The full process, gates and capability order are in `docs/blazor-migration-loop.md`;
read it first. Run commands from the repo root unless a step says `WPF/`. In Git Bash, `dotnet` is
`"/c/Program Files/dotnet/dotnet.exe"`.

**Input**: a capability id, or `next` for the first capability in the doc's order that has no rows in
`re-write/scenario-coverage.md`. If none is left, report that the goal is met and stop.

## Rules

- No spec, no code. Write and validate the change before touching `re-write/`.
- Keep every existing scenario heading. Carry known gaps over unchanged.
- MudBlazor only. Ask before any other NuGet package.
- Never launch the WPF app. Never push to `main` or force-push.
- Stop and report on a stop condition from the doc instead of guessing.
- Headless runs (`scripts/run-migration.sh`) allow only the commands listed in that script. Use one plain command per
  Bash call: no shell loops, no variable assignments (`X=...;`), no `$(...)`. Prefer the Read, Grep and Glob tools to
  `find`, `grep` or `cat` pipelines. If a call is blocked, do not retry variants of it: use a dedicated tool, or skip
  the step and name it in the report. A blocked step that this skill marks as a gate is a stop condition.
- Also stop and report, without a workaround, when:
  - the delta would remove a requirement or drop a scenario;
  - the work would edit a protected file: either `SpecCoverageTests.cs`, `re-write/tests/ExpenseIt.Web.Tests/Harness/`,
    `scripts/`, this skill, `docs/blazor-migration-loop.md`, `WPF/openspec/config.yaml` or `AGENTS.md`;
  - you have a question only the user can answer.

  A gate or harness fix is its own change. `scripts/run-migration.sh` checks these after the run and fails it.
- MODIFIED rule: a `## MODIFIED Requirements` entry copies the whole requirement block from the main spec, every
  `#### Scenario:` included, and then edits the text. If a migration makes a scenario obsolete, stop and report:
  retiring it is the user's decision.
- No `python`, `py` or `jq`: they aren't installed. Use `node -e`, or the Read and Grep tools.

## Steps

1. Pre-flight, a gate: run `bash scripts/check-stranded-prs.sh` from the repo root. Exit 0: continue. Exit 1: a merged
   PR never reached `blazor-rewrite`; stop and report the PRs it lists (a stop condition). Exit 2, or the call is
   blocked: the check could not run; stop and report that too. Never skip this step.
   Then pick the capability and the change name `migrate-<cap>-to-blazor-web`. Find the previous change branch
   (the newest open `migrate-*` PR's branch); base the new branch on it, or on `origin/blazor-rewrite`
   if every earlier PR is merged: `git checkout -b <change> <base>`.
2. Read `openspec show <cap> --type spec`, `WPF/system.md` for the capability's gaps, its WPF view and model files,
   and its tests in `WPF/ExpenseItDemo.Tests`.
3. In `WPF/`: `openspec new change <change>`, then write `proposal.md`, the delta in `specs/<cap>/spec.md`,
   `design.md` and `tasks.md` using `openspec instructions <artifact> --change <change> --json`.
   Gate: `openspec validate <change> --strict`.
4. Implement the tasks in order in `re-write/src/ExpenseIt.Web`, ticking `- [x]` as each lands.
   Gate: `dotnet build re-write/ExpenseIt.Web.slnx -c Release -warnaserror` (Release, so a locally running app
   doesn't lock the output).
5. Write one test per web scenario in `re-write/tests/ExpenseIt.Web.Tests` (`Unit/` with bUnit, `E2E/` with the
   `WebAppFixture` and `Evidence.ScreenshotAsync`). Add the capability's rows to `re-write/scenario-coverage.md`, and
   `web-only` rows for new web scenarios to `WPF/ExpenseItDemo.Tests/scenario-coverage.md`.
   Scope e2e locators: the dialog is an overlay on the main screen, so both are in the DOM at once. Locate dialog
   controls inside `.mud-dialog`, and main-screen controls outside it. Never use a bare `.mud-select` or `.mud-input`
   filter (it matched two elements once the dialog existed).
6. Run all gates from the doc, with `EVIDENCE_DIR=re-write/evidence/<change>` on the web test run.
   Check the doc's "Lessons" table before debugging a MudBlazor or Playwright failure.
   Look at two or three screenshots to check they show the scenario's outcome.
7. Stage explicit paths only (never `git add -A`), and restore any tracked `Properties/*.Designer.cs` the build
   modified. Commit (message: what changed and why, the change folder, test counts), push with
   `git push -u origin <change>`, and open the PR with `gh pr create --base <base> --head <change>`. The body links
   the change folder, the evidence folder, the coverage report, the test counts, the manual rows to walk, and any new
   dependency approvals, and embeds two or three screenshots. It says the run's cost follows as a comment from
   `scripts/run-migration.sh`; never put a cost figure in the body.
8. Update the wiki page "Blazor-Migration": clone it with exactly
   `git clone -q https://github.com/<owner>/<repo>.wiki.git <scratchpad>/wiki` (one command, nothing piped), edit
   `Blazor-Migration.md` with the Edit tool. The clone has no git identity, and this machine has no global one. So read
   the repo's identity with `git -C <repo root> config user.name` and `git -C <repo root> config user.email`, and set
   it in the clone with `git -C <scratchpad>/wiki config user.name "<name>"` and the same for `user.email`. Then run
   `git -C <scratchpad>/wiki add`, `commit` and `push`. Every git command here is a separate call. Add or update the change's row in the "Changes" table with status, PR link and test counts. Leave the
   "Run cost" table to the wrapper.
9. Report: the PR link, test counts, manual scenarios, anything skipped, and the next capability. No cost figure: the
   wrapper reports the exact cost after the run.
