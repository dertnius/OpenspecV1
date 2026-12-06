# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- The sources for the content are this repo's `AGENTS.md` (105 lines), `docs/blazor-migration-loop.md` (iteration,
  gates, stop conditions, D1 to D5, three lessons tables), `docs/blazor-migration-run-report.md`, the skill
  `WPF/.claude/skills/migrate-capability-to-blazor/SKILL.md`, and the archived change
  `harden-headless-migration-run`.
- The reference template asks for under 150 lines in `AGENTS.md` and puts long procedures in `docs/`, linked under
  "More detail". This repo already splits that way (`AGENTS.md` and `docs/blazor-migration-loop.md`).
- The target repos are on GitLab. Their agents may be Claude Code or GitHub Copilot CLI; both read `AGENTS.md`.
- This machine has Windows PowerShell 5.1 only. No `pwsh`, no Docker, no WSL distribution. The devcontainer (Linux)
  has no `pwsh` either.
- WPF builds and tests run on Windows only. The script itself must run on Linux too, for example on a GitLab Linux
  runner or in a devcontainer.
- No known gap from `WPF/system.md` is involved: no app behavior changes. The playbook carries the rule "keep every
  known gap; a fix is its own change" to the target repo.

## Goals / Non-Goals

**Goals:**
- One self-contained file. Copy `New-WpfMigrationAgentsMd.ps1` into any repo or run it from here; it needs nothing
  but `pwsh` 7.2+ and, optionally, `git`.
- Same output bytes on Windows and Linux for the same input.
- Generated text that is true for the target repo, or clearly a `<...>` placeholder. Never ExpenseIt facts presented
  as the target's facts.

**Non-Goals:**
- Reading the WPF code semantically (bindings, commands, behavior). The script lists files; the agent and the user
  write specs.
- Keeping generated files in sync after edits. The output is a starting point the team owns.

## Decisions

### 1. Templates live in the script as here-strings

The two documents are single-quoted here-strings in the script, with `{{TOKEN}}` markers that the script replaces, and
`{{#SECTION}} ... {{/SECTION}}` blocks that it keeps or drops (for the web stack, and for facts that weren't found).

- Alternative: template files next to the script. Rejected: the script would stop being one file to copy.
- Alternative: build the text line by line in code. Rejected: hard to review against the reference template.

### 2. Discovery is file-based and read-only

| Fact | How | Fallback |
|---|---|---|
| Solutions | `*.sln`, `*.slnx` under `-Path` | `<solution>` |
| WPF projects | `*.csproj` containing `<UseWPF>true</UseWPF>` | none found: exit 2 |
| Target framework | `<TargetFramework>` or `<TargetFrameworks>` of the WPF projects | `<tfm>` |
| Test projects | `*.csproj` referencing `xunit`, `NUnit` or `MSTest` | `<test project>` and the "add characterization tests first" rule stays |
| Views | `*.xaml` whose root is `Window`, `UserControl` or `Page` (not `App.xaml`, not resource dictionaries) | `<views>` |
| View models, model, validation | folder names `ViewModels`, `Models`/`Model`, `Validation*`, and `*ViewModel.cs` | `<...>` |
| Generated files | `Properties/*.Designer.cs`, `*.g.cs` exist | the generic list (`bin/`, `obj/`) |
| OpenSpec | `openspec/config.yaml` under `-Path` or one level down; its folder is the OpenSpec root for commands | `<openspec root>` and a note to run `openspec init` |
| Default branch | `git -C <Path> symbolic-ref --short refs/remotes/origin/HEAD` | `<main>` |

The script ignores `bin/`, `obj/`, `.git/`, `node_modules/` and any folder that starts with `.`. It never runs
`dotnet`, never builds, and writes only the two output files.

### 3. The web stack selects playbook sections

| Section | `BlazorMudBlazor` | `Blazor` | `Other` |
|---|---|---|---|
| Generic rules (git hygiene, gates, Release builds, evidence, headless runs, stacked MRs) | yes | yes | yes |
| Blazor Server + bUnit + Playwright (round trip, async disposal, locators, screenshots) | yes | yes | no |
| MudBlazor (tooltip locator, `MudMenu` and Escape, bound values, `mud-input-error`, dialog scoping) | yes | no | no |
| `AGENTS.md` conventions line | "MudBlazor only, no other component libraries" | "Blazor, `<component library>`" | `<web stack>` |

### 4. Content kept and generalized

- `AGENTS.md`: the six template sections. Commands: OpenSpec list, show, validate; WPF build with `-warnaserror`;
  tests and the characterization rule; web build and test with `-c Release`; the `glab mr` commands. Boundaries:
  Always / Ask first / Never from this repo, minus ExpenseIt specifics (`openspec-setup.env`, FlaUI, `vally`).
- Playbook sections: 1 iteration and gates, 2 writing the delta (keep headings, host-neutral wording, `web-only` and
  `wpf-only` rows, `skip_specs`), 3 stop conditions and protected files, 4 decision log, 5 lessons, 6 stacked MRs
  and archive order.
- The decision log is an empty `D1...` table, followed by "decisions every WPF migration meets" with ExpenseIt's
  choice as the example: modal dialogs as overlays, chart or child windows, keyboard shortcuts the browser reserves,
  access keys, known gaps. They are labelled as examples, not decisions for the target.
- Machine-specific lessons become generic rules: "no `python` or `jq` on this machine" becomes "check which tools
  exist before relying on them", and the Git Bash `dotnet` path becomes a placeholder.
- Claude Code specifics in the headless lessons (`claude -p`, `--max-budget-usd`, `AskUserQuestion`,
  `MSYS_NO_PATHCONV`) are kept as the example of each rule, after an agent-neutral rule text.
- GitLab: "merge request", `glab mr create/list/view`, never `glab mr merge`; the merge-stack rule says "retarget the
  MR's target branch first"; CI is `.gitlab-ci.yml` with a Windows runner for the WPF jobs.

### 5. Output and safety

- `-OutDir` defaults to `-Path`. Tests write to a scratch folder, so the script is verified without touching a repo.
- If `AGENTS.md` or `docs/wpf-web-migration.md` exists in `-OutDir`, the script prints both paths and exits 1,
  unless `-Force` is given. It never deletes anything.
- Files are written with `[IO.File]::WriteAllText` and `UTF8Encoding($false)`, with `\n` line endings, so the bytes
  match on Windows and Linux.
- After writing, the script counts the lines of `AGENTS.md` and warns if there are 150 or more.
- Exit codes: 0 written; 1 refused to overwrite; 2 bad input (path missing, no WPF project).

## Risks / Trade-offs

- [Generated text goes stale as this repo learns more] -> The script is the single place to update. The playbook
  footer names the source repo and the generation date.
- [Detection picks the wrong project in a repo with several WPF apps] -> The script lists every WPF project it found
  in Layout and leaves the choice of the one to migrate as a placeholder when there is more than one.
- [The Linux run is not proved on this machine] -> Task 1.1 asks whether to add `pwsh` to the devcontainer. Without
  it, the Linux run is a manual check for the user, and the PR says so.
- [Pester tests would be stronger than run-and-inspect checks] -> Pester is a new dependency (ask first). The tasks
  verify with fixed runs and `Select-String` checks instead.
