<#
.SYNOPSIS
    Writes AGENTS.md and docs/wpf-web-migration.md for a WPF repo that is being migrated to the web.

.DESCRIPTION
    Scans the repo at -Path (read-only: solutions, WPF projects, target framework, test projects, XAML views,
    view models, model and validation folders, generated files, the OpenSpec root, the default branch) and writes
    two files to -OutDir:

      AGENTS.md                   under 150 lines; Project, Commands, Workflow, Layout, Conventions, Boundaries,
                                  More detail
      docs/wpf-web-migration.md   the playbook: iteration and gates, writing the delta, stop conditions,
                                  decisions, lessons (trap -> rule), merge requests and archive order

    What the scan cannot find stays a <...> placeholder. The rules and lessons come from the ExpenseIt WPF-to-Blazor
    migration. The wording is for GitLab (merge requests, glab). The output is UTF-8 without BOM, with LF line
    endings, so it is byte-identical on Windows and Linux.

    Exit codes: 0 written; 1 refused to overwrite (use -Force); 2 bad input (path missing, no WPF project).

.PARAMETER Path
    Root of the WPF repo to scan.

.PARAMETER OutDir
    Where to write the two files. Default: -Path.

.PARAMETER WebStack
    BlazorMudBlazor (default), Blazor or Other. Selects the stack lessons in the playbook and the web wording.

.PARAMETER Force
    Overwrite AGENTS.md and docs/wpf-web-migration.md if they exist.

.EXAMPLE
    pwsh ./scripts/New-WpfMigrationAgentsMd.ps1 -Path ~/src/orders-wpf

.EXAMPLE
    pwsh ./scripts/New-WpfMigrationAgentsMd.ps1 -Path C:\src\orders-wpf -OutDir C:\temp\preview -WebStack Other
#>

#Requires -Version 7.2

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Path,
    [string] $OutDir,
    [ValidateSet('BlazorMudBlazor', 'Blazor', 'Other')] [string] $WebStack = 'BlazorMudBlazor',
    [switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Fail([string] $Message, [int] $Code) {
    [Console]::Error.WriteLine($Message)
    exit $Code
}

function Get-OrdinalSorted([string[]] $Items) {
    $a = @($Items | Where-Object { $_ } | Select-Object -Unique)
    [Array]::Sort($a, [StringComparer]::Ordinal)
    return , $a
}

# ---------------------------------------------------------------------------------------------------------------
# Discovery (read-only)
# ---------------------------------------------------------------------------------------------------------------

$SkipDirs = @('bin', 'obj', 'node_modules')

function Get-RepoFiles([string] $Root) {
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($Root)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        foreach ($sub in [IO.Directory]::EnumerateDirectories($dir)) {
            $name = [IO.Path]::GetFileName($sub)
            if ($name.StartsWith('.') -or $SkipDirs -contains $name.ToLowerInvariant()) { continue }
            $stack.Push($sub)
        }
        foreach ($file in [IO.Directory]::EnumerateFiles($dir)) { $file }
    }
}

function Get-Rel([string] $Root, [string] $Full) {
    [IO.Path]::GetRelativePath($Root, $Full).Replace('\', '/')
}

function Get-RelDir([string] $Root, [string] $File) {
    $d = Get-Rel $Root ([IO.Path]::GetDirectoryName($File))
    if ($d -eq '.') { return '' }
    return "$d/"
}

if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    Write-Fail "Path not found or not a folder: $Path" 2
}
$Root = (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\', '/')
if (-not $OutDir) { $OutDir = $Root }

$files = @(Get-RepoFiles $Root)
$rel = @{}
foreach ($f in $files) { $rel[$f] = Get-Rel $Root $f }

$solutions = Get-OrdinalSorted @($files | Where-Object { $_ -match '\.(sln|slnx)$' } | ForEach-Object { $rel[$_] })

$apps = [System.Collections.Generic.List[object]]::new()
$tests = [System.Collections.Generic.List[object]]::new()
foreach ($proj in ($files | Where-Object { $_ -like '*.csproj' })) {
    $xml = [IO.File]::ReadAllText($proj)
    $tfm = if ($xml -match '<TargetFrameworks?>\s*([^<]+?)\s*</TargetFrameworks?>') { $Matches[1] } else { '<tfm>' }
    $fw = $null
    if ($xml -match 'Include="xunit') { $fw = 'xUnit' }
    elseif ($xml -match 'Include="NUnit"') { $fw = 'NUnit' }
    elseif ($xml -match 'Include="MSTest') { $fw = 'MSTest' }
    $info = [pscustomobject]@{
        File = $rel[$proj]; Name = [IO.Path]::GetFileNameWithoutExtension($proj)
        Dir = Get-RelDir $Root $proj; Full = [IO.Path]::GetDirectoryName($proj); Tfm = $tfm; Framework = $fw
    }
    if ($fw) { $tests.Add($info) }
    elseif ($xml -match '(?i)<UseWPF>\s*true\s*</UseWPF>') { $apps.Add($info) }
}
function Get-ByFileOrdinal($Projects) {
    $items = @($Projects)
    $sorted = @(foreach ($k in (Get-OrdinalSorted @($items | ForEach-Object { $_.File }))) {
            $items | Where-Object { $_.File -ceq $k }
        })
    return , $sorted
}
$apps = Get-ByFileOrdinal $apps
$tests = Get-ByFileOrdinal $tests
if ($apps.Count -eq 0) {
    Write-Fail "No WPF project found under $Root (no *.csproj with <UseWPF>true</UseWPF> outside test projects)." 2
}

function Get-Views([string] $ProjectFull) {
    $names = foreach ($f in $files) {
        if ($f -notlike '*.xaml' -or -not $f.StartsWith($ProjectFull)) { continue }
        $text = [IO.File]::ReadAllText($f)
        if ($text -match '(?s)^\s*(?:<\?xml.*?\?>\s*)?(?:<!--.*?-->\s*)*<([A-Za-z_][\w.:-]*)') {
            $local = ($Matches[1] -split ':')[-1]
            if ($local -in 'Window', 'UserControl', 'Page') { [IO.Path]::GetFileNameWithoutExtension($f) }
        }
    }
    Get-OrdinalSorted @($names)
}

function Get-Dirs([string] $ProjectFull, [string] $Pattern) {
    $dirs = foreach ($f in $files) {
        if (-not $f.StartsWith($ProjectFull)) { continue }
        $d = [IO.Path]::GetDirectoryName($f)
        while ($d.Length -gt $ProjectFull.Length) {
            if ([IO.Path]::GetFileName($d) -match $Pattern) { (Get-Rel $Root $d) + '/' }
            $d = [IO.Path]::GetDirectoryName($d)
        }
    }
    Get-OrdinalSorted @($dirs)
}

function Format-NameList([string[]] $Items, [string] $Placeholder, [int] $Max = 10) {
    if (-not $Items -or $Items.Count -eq 0) { return $Placeholder }
    $shown = @($Items | Select-Object -First $Max | ForEach-Object { "``$_``" })
    $text = $shown -join ', '
    if ($Items.Count -gt $Max) { $text += " and $($Items.Count - $Max) more" }
    return $text
}

$generated = [System.Collections.Generic.List[string]]::new()
$generated.Add('`bin/`'); $generated.Add('`obj/`')
if ($files | Where-Object { $rel[$_] -match '(^|/)Properties/[^/]+\.Designer\.cs$' } | Select-Object -First 1) {
    $generated.Add('`Properties/*.Designer.cs`')
}
if ($files | Where-Object { $_ -like '*.g.cs' } | Select-Object -First 1) { $generated.Add('`*.g.cs`') }

# OpenSpec root: the repo itself or one folder down.
$openspecRoot = $null
if (Test-Path -LiteralPath (Join-Path $Root 'openspec/config.yaml')) { $openspecRoot = '' }
else {
    $sub = Get-OrdinalSorted @(Get-ChildItem -LiteralPath $Root -Directory |
        Where-Object { -not $_.Name.StartsWith('.') -and (Test-Path -LiteralPath (Join-Path $_.FullName 'openspec/config.yaml')) } |
        ForEach-Object { $_.Name })
    if ($sub.Count -gt 0) { $openspecRoot = "$($sub[0])/" }
}

$defaultBranch = '<main>'
if (Get-Command git -ErrorAction SilentlyContinue) {
    $head = & git -C $Root symbolic-ref --short refs/remotes/origin/HEAD 2>$null
    if ($LASTEXITCODE -eq 0 -and $head) { $defaultBranch = ($head.Trim() -replace '^origin/', '') }
}

# ---------------------------------------------------------------------------------------------------------------
# Values for the templates
# ---------------------------------------------------------------------------------------------------------------

$isBlazor = $WebStack -ne 'Other'
$isMud = $WebStack -eq 'BlazorMudBlazor'

$appName = if ($apps.Count -eq 1) { $apps[0].Name } else { '<app name>' }
$tfms = Get-OrdinalSorted @($apps | ForEach-Object { $_.Tfm })
$tfmText = ($tfms | ForEach-Object { "``$_``" }) -join ', '

$wpfBuild = ($apps | ForEach-Object { "``dotnet build $($_.File) -warnaserror``" }) -join ' and '
$wpfBuildCmds = ($apps | ForEach-Object { "dotnet build $($_.File) -warnaserror" }) -join "`n"
if ($tests.Count -gt 0) {
    $wpfTest = ($tests | ForEach-Object { "``dotnet test $($_.File)``" }) -join ' and '
    $wpfTestCmds = ($tests | ForEach-Object { "dotnet test $($_.File)" }) -join "`n"
}
else {
    $wpfTest = '`<test project>`: none yet. Add characterization tests before the first migration'
    $wpfTestCmds = 'dotnet test <test project>'
}

if ($null -eq $openspecRoot) {
    $openspecLine = 'Run OpenSpec commands from the repo root. There is no `openspec/` folder yet: run `openspec init` first.'
    $specsDir = 'openspec/specs/'
    $gateCd = ''
}
elseif ($openspecRoot -eq '') {
    $openspecLine = 'Run OpenSpec commands from the repo root, where the OpenSpec root lives.'
    $specsDir = 'openspec/specs/'
    $gateCd = ''
}
else {
    $openspecLine = "Run OpenSpec commands from ``$openspecRoot``, where the OpenSpec root lives."
    $specsDir = "${openspecRoot}openspec/specs/"
    $gateCd = $openspecRoot.TrimEnd('/')
}
$openspecValidate = 'openspec validate <change> --strict && openspec validate --specs --strict'
$openspecGate = if ($gateCd) { "(cd $gateCd && $openspecValidate)" } else { $openspecValidate }

switch ($WebStack) {
    'BlazorMudBlazor' {
        $webStackText = 'Blazor Web App, Interactive Server, MudBlazor'
        $webConvention = 'The web UI is Blazor (Interactive Server) with **MudBlazor only**, no other component libraries.'
        $depException = ', other than MudBlazor in the web app'
    }
    'Blazor' {
        $webStackText = 'Blazor Web App, Interactive Server'
        $webConvention = 'The web UI is Blazor (Interactive Server) with `<component library>`.'
        $depException = ''
    }
    'Other' {
        $webStackText = '`<web stack>`'
        $webConvention = 'The web UI is `<web stack>`.'
        $depException = ''
    }
}
if ($isBlazor) {
    $webBuild = '`dotnet build <web solution> -c Release -warnaserror`'
    $webTest = '`dotnet test <web solution> -c Release --no-build` (layers `unit` and `e2e`)'
    $webBuildCmd = 'dotnet build <web solution> -c Release -warnaserror'
    $webTestCmd = 'EVIDENCE_DIR=<web>/evidence/<change> dotnet test <web solution> -c Release --no-build'
}
else {
    $webBuild = '`<web build command>`'
    $webTest = '`<web test command>` (unit and e2e layers)'
    $webBuildCmd = '<web build command>'
    $webTestCmd = 'EVIDENCE_DIR=<web>/evidence/<change> <web test command>'
}

# Layout
$layout = [System.Collections.Generic.List[string]]::new()
foreach ($app in $apps) {
    $where = if ($app.Dir) { $app.Dir } else { './' }
    $layout.Add("- ``$where``: the WPF app (``$([IO.Path]::GetFileName($app.File))``, ``$($app.Tfm)``).")
    $layout.Add("  - Views: $(Format-NameList (Get-Views $app.Full) '`<views>`').")
    $layout.Add("  - View models: $(Format-NameList (Get-Dirs $app.Full '^ViewModels?$') '`<view models, or code-behind>`').")
    $layout.Add("  - Model: $(Format-NameList (Get-Dirs $app.Full '^Models?$') '`<model classes>`').")
    $layout.Add("  - Validation rules: $(Format-NameList (Get-Dirs $app.Full '^Validation') '`<validation rules>`').")
}
if ($apps.Count -gt 1) { $layout.Add('- Migrate first: `<which WPF app>`.') }
foreach ($t in $tests) {
    $layout.Add("- ``$($t.Dir)``: $($t.Framework) tests (``$([IO.Path]::GetFileName($t.File))``).")
}
if ($solutions.Count -gt 0) { $layout.Add("- Solutions: $(Format-NameList $solutions '').") }
$layout.Add('- `<web/>`: the web app (target): source, tests (`unit`, `e2e`), `scenario-coverage.md`, `evidence/<change>/`.')
if ($null -eq $openspecRoot) {
    $layout.Add('- `openspec/` (to create): `config.yaml`, `specs/<capability>/spec.md`, `changes/`.')
}
else {
    $layout.Add("- ``${openspecRoot}openspec/``: OpenSpec root: ``config.yaml``, ``specs/<capability>/spec.md``, ``changes/``.")
}
$layout.Add('- `docs/`: the migration playbook and process docs.')

$date = [DateTime]::UtcNow.ToString('yyyy-MM-dd')

$tokens = [ordered]@{
    DATE              = $date
    APP_NAME          = $appName
    TFMS              = $tfmText
    WEB_STACK         = $webStackText
    WEB_CONVENTION    = $webConvention
    DEP_EXCEPTION     = $depException
    SPECS_DIR         = $specsDir
    OPENSPEC_LINE     = $openspecLine
    OPENSPEC_PREFIX   = $(if ($openspecRoot) { $openspecRoot } else { '' })
    OPENSPEC_GATE     = $openspecGate
    WPF_BUILD         = $wpfBuild
    WPF_TEST          = $wpfTest
    WPF_BUILD_CMDS    = $wpfBuildCmds
    WPF_TEST_CMDS     = $wpfTestCmds
    WEB_BUILD         = $webBuild
    WEB_TEST          = $webTest
    WEB_BUILD_CMD     = $webBuildCmd
    WEB_TEST_CMD      = $webTestCmd
    DEFAULT_BRANCH    = $defaultBranch
    GENERATED         = ($generated -join ', ')
    LAYOUT            = ($layout -join "`n")
}
$sections = @{ BLAZOR = $isBlazor; MUDBLAZOR = $isMud }

function Expand-Template([string] $Text) {
    $Text = $Text -replace "`r`n", "`n"
    foreach ($name in $sections.Keys) {
        $pattern = "(?s)\{\{#$name\}\}\n(.*?)\{\{/$name\}\}\n"
        $keep = $sections[$name]
        $Text = [regex]::Replace($Text, $pattern, { param($m) if ($keep) { $m.Groups[1].Value } else { '' } })
    }
    foreach ($key in $tokens.Keys) { $Text = $Text.Replace("{{$key}}", [string]$tokens[$key]) }
    if ($Text -match '\{\{[#/]?[A-Z_]+\}\}') { throw "Unexpanded template marker: $($Matches[0])" }
    return $Text.TrimEnd("`n") + "`n"
}

# ---------------------------------------------------------------------------------------------------------------
# AGENTS.md template
# ---------------------------------------------------------------------------------------------------------------

$agentsTemplate = @'
# AGENTS.md

<!-- Generated by New-WpfMigrationAgentsMd.ps1 on {{DATE}}. Replace every <...> and delete what does not apply.
     Keep this file under 150 lines: it loads into every session. Long procedures live in docs/wpf-web-migration.md. -->

## Project

{{APP_NAME}} is a WPF desktop app ({{TFMS}}, Windows only) that is being rewritten as a web app in `<web/>`.
Web stack: {{WEB_STACK}}. Both apps run side by side until the web app covers every capability.

Spec-driven development with OpenSpec: **no spec, no code.** The specs in `{{SPECS_DIR}}` are the contract for both
apps. Do not change behavior a spec describes without a change that updates the spec. Known gaps (bugs the specs pin)
are rebuilt in the web app as they are; fixing one is its own change, for both apps.

## Commands

{{OPENSPEC_LINE}}

- Specs and changes: `openspec list --specs`, `openspec list`, `openspec show <id> --type spec`
- Validate: `openspec validate <change> --strict` and `openspec validate --specs --strict`
- Build WPF: {{WPF_BUILD}}. Windows only.
- Test WPF: {{WPF_TEST}}
  - Characterization tests pin today's behavior, known bugs included. Name each test `"<capability> / <Scenario>"`
    after the spec scenario it proves. A coverage gate fails when a scenario has neither a test nor a row in
    `scenario-coverage.md` (`automated`, `manual`, `web-only`).
- Build the web app: {{WEB_BUILD}}
- Test the web app: {{WEB_TEST}}
  - Same naming rule. The web `scenario-coverage.md` lists every scenario of each migrated capability as
    `automated`, `manual` or `wpf-only`, with a reason.
  - Evidence: set `EVIDENCE_DIR=<web>/evidence/<change>` and every e2e test saves a screenshot there.
- Merge requests: `glab mr create`, `glab mr list`, `glab mr view`. Never `glab mr merge`: a person merges.
- CI: `.gitlab-ci.yml`. WPF jobs need a Windows runner; OpenSpec and web jobs can run on Linux.

Before ticking a task done, run validate, build, and test.

## Workflow

1. **Explore:** read `{{SPECS_DIR}}` and the open changes before touching code.
2. **Propose:** one OpenSpec change per capability, named `migrate-<capability>-to-web`, with `proposal.md`,
   `design.md`, `tasks.md` and spec deltas. Validate with `--strict`, then wait for human approval.
3. **Apply:** implement the tasks in order, tick `- [x]` as you go, and stay in scope.
4. **Archive:** right after the merge request merges, before the next change starts.

The loop for one capability, its gates, stop conditions, decisions and lessons: `docs/wpf-web-migration.md`.

## Layout

{{LAYOUT}}

## Conventions

- C# on {{TFMS}}. {{WEB_CONVENTION}}
- Capability IDs are kebab-case noun phrases that name behavior, not classes, for example `expense-line-items`.
  Change names are kebab-case and start with a verb.
- Every requirement uses SHALL/MUST and has at least one `#### Scenario:` with GIVEN/WHEN/THEN.
- Specs describe behavior only: no XAML, layout, colors, or class names.
- Never rename or drop a scenario heading: tests are matched by heading. A MODIFIED requirement copies the whole
  block from the main spec, every scenario included.
- If code and spec disagree, fix the spec first through a change, never silently.
- Small fixes such as typos, formatting, and dependency bumps skip the proposal.
- Match the style of the file you are editing over any general preference.

## Boundaries

Always:
- Read a file before you edit it.
- Keep changes to what the task asks for. Mention other problems you notice instead of fixing them.
- Use one change per branch and per merge request, and link the change folder in it.
- Stage explicit paths. `git add -A` sweeps in editor folders and files the build regenerated.
- Check that a tool exists before relying on it (`python`, `jq` and others may be missing).

Ask first:
- Adding a NuGet or npm dependency{{DEP_EXCEPTION}}.
- Changing `{{OPENSPEC_PREFIX}}openspec/config.yaml`, CI configuration, or the devcontainer setup.
- Deleting files.
- Fixing a known gap, removing a capability, or any behavior change the web doesn't force.

Never:
- Commit secrets, or read `.env` files and credentials.
- Push to `{{DEFAULT_BRANCH}}`, force-push, or rewrite history.
- Merge a merge request.
- Edit a coverage gate or a test harness to make a check pass. A gate fix is its own change.
- Edit generated files: {{GENERATED}}. Restore one the build regenerated (`git checkout -- <file>`) before committing.

## More detail, loaded only when needed

- Migration loop, gates, stop conditions, decisions and lessons: `docs/wpf-web-migration.md`
- Capability overview and known gaps: `<docs/system.md>`
'@

# ---------------------------------------------------------------------------------------------------------------
# docs/wpf-web-migration.md template
# ---------------------------------------------------------------------------------------------------------------

$playbookTemplate = @'
# WPF to web migration playbook

<!-- Generated by New-WpfMigrationAgentsMd.ps1 on {{DATE}} from the lessons of a WPF-to-Blazor migration
     (ExpenseIt). The team owns this file now: edit it as you learn, and keep AGENTS.md pointing here. -->

How to migrate {{APP_NAME}} to the web one capability at a time, with OpenSpec specs as the contract for both apps,
and how to let an agent run the loop unattended. Web stack: {{WEB_STACK}}.

## Goal

> Every capability in `{{SPECS_DIR}}` has rows in the web app's `scenario-coverage.md`, every one of its scenarios is
> automated in the web app or justified as `manual` or `wpf-only`, and each migration is a reviewed merge request with
> evidence.

## 0. Before the first migration

1. **Baseline specs.** One capability per behavior area of the WPF app. Every requirement uses SHALL/MUST and has
   GIVEN/WHEN/THEN scenarios. Specs describe behavior, never XAML or class names.
2. **Characterization tests** in the WPF app, named `"<capability> / <Scenario>"`, that pin today's behavior, bugs
   included. Mark a test that pins a known bug, for example `[Trait("Gap", "true")]`.
3. **Known gaps** in `<docs/system.md>`: each bug numbered, with the capability that pins it.
4. **Two coverage gates**, one test per test project. Each fails when a scenario of a spec, or of an open change's
   delta, has neither a test nor a row in that project's `scenario-coverage.md`.
5. **A web shell** as the first change: the empty web app, its unit and e2e test harness, and the web coverage gate.
6. **The decisions** in section 4, made by a person. The loop applies them; it never reopens them.

## 1. The iteration

```
 pick next capability ---> branch ---> change artifacts ---> validate --strict
        ^                                                          |
        |                                                          v
  status page + MR <--- evidence <--- all tests green <--- implement + tests
```

| # | Step | Command or artifact | Gate before the next step |
|---|---|---|---|
| 1 | Pick | Next capability in dependency order, skipping those with web rows | One capability picked |
| 2 | Branch | `git checkout -b migrate-<cap>-to-web <previous change branch>` (stacked) | Branch name = change name |
| 3 | Read | `openspec show <cap> --type spec`, the WPF views and model, the capability's WPF tests | |
| 4 | Scaffold | `openspec new change migrate-<cap>-to-web` | `.openspec.yaml` exists |
| 5 | Artifacts | `proposal.md`, `specs/<cap>/spec.md` (delta), `design.md`, `tasks.md` (section 2) | `openspec validate <change> --strict` |
| 6 | Implement | The web app. Tick each task `- [x]` as it lands | Web build with warnings as errors |
| 7 | Tests | One test per web scenario, named `"<cap> / <Scenario>"`, layer `unit` or `e2e`. Rows in both `scenario-coverage.md` files | Both coverage gates pass |
| 8 | Full check | The gates below | All green |
| 9 | Evidence | `EVIDENCE_DIR=<web>/evidence/<change>` on the web test run | One screenshot per e2e test, plus the coverage report |
| 10 | Merge request | One commit per change, `glab mr create`, target = previous change branch | MR open, links the change folder and evidence |
| 11 | Status page | One row per change on the wiki or status page: status, MR link, test and scenario counts | Page pushed |

Archive each change right after its merge request merges, oldest first (section 6).

### Gates

Run from the repo root:

```bash
{{OPENSPEC_GATE}}
{{WPF_BUILD_CMDS}}
{{WPF_TEST_CMDS}}
{{WEB_BUILD_CMD}}
{{WEB_TEST_CMD}}
```

## 2. Writing the delta

The specs are the contract for both apps while both run. So:

- Keep every existing scenario heading. Tests are matched by heading, and renaming one breaks the WPF gate.
- A MODIFIED requirement copies the whole block from the main spec, every scenario included.
- Reword WPF-only requirement text to be host-neutral, or say "On the desktop, ..." and "In the web app, ...".
- Add a web scenario only where the web behavior differs (for example "No Exit in the web app"). Mark it `web-only`
  in the WPF matrix.
- A scenario that only holds on the desktop, or needs a screen that is not migrated yet, is `wpf-only` in the web
  matrix, with the reason. The change that migrates the missing screen flips it to automated.
- No visible behavior change beyond what the web forces. Known gaps are carried over as they are. Fixing a gap is its
  own change, for both apps.
- If no requirement changes at all, set `skip_specs: true` in `.openspec.yaml` and say why in the proposal, instead of
  inventing a delta. Prove the behavior with e2e tests.
- Name, in the proposal, the decision (section 4) behind each web difference.

## 3. Stop conditions

Stop and report instead of guessing when:

- A gate fails twice on the same step after a fix attempt.
- The capability needs a decision only a person can make: a new package, removing a capability, fixing a known gap,
  or a behavior change the web doesn't force.
- A delta would rename or drop an existing scenario, or remove a requirement.
- The work would edit a protected file: the coverage gates, the test harnesses, `scripts/`, the agent skills,
  this playbook, `{{OPENSPEC_PREFIX}}openspec/config.yaml`, `AGENTS.md`. A gate or harness fix is its own change.
- A question only a person can answer. A headless run can't ask, so a question ends the run.
- A merged merge request never reached `{{DEFAULT_BRANCH}}` (it merged into a dead branch), or that check could not run.
  Land the stranded work first, in its own merge request.

## 4. Decisions

Record each decision before the loop runs. A change applies them as written and must not reopen them.

| # | Decision | Effect on the specs and the web app |
|---|---|---|
| D1 | `<decision>` | `<effect>` |

Decisions every WPF migration meets. The right-hand column is what the ExpenseIt migration chose: an example, not a
decision for this repo.

| Topic | Why it matters on the web | Example choice |
|---|---|---|
| Modal dialogs and owned windows | A browser has no OS windows and no window ownership | A modal overlay on the main screen; Esc and Cancel close it |
| Secondary windows (charts, tools) | Pop-ups get blocked; a second window has no owner | No extra windows. An inline preview stays; the button that opened the window is disabled with the tooltip "Not available in the web app" |
| Keyboard shortcuts | Browsers reserve some (Ctrl+N; Ctrl+Shift+C opens DevTools) | A Ctrl+K command bar with the commands; the desktop shortcut scenario becomes `wpf-only` |
| Access keys (Alt+letter) | Browsers keep some Alt keys, the `accesskey` modifier differs per browser, and a headless test can't prove which keys reach the page | No access keys in the web app: Tab order plus command-bar commands. Access-key scenarios become `wpf-only` |
| Known gaps | Fixing a bug during the migration hides a behavior change | Keep every gap; a fix is its own change, for both apps |
| Exit and app lifetime | A page has no Exit | The scenario becomes `web-only` "No Exit in the web app" |
| Screens not migrated yet | A button with nothing behind it | Disabled with a tooltip until its change lands. No empty placeholders: no spec, no code |

## 5. Lessons: trap -> rule

Each of these cost a retry in the ExpenseIt migration. Handle them up front.

### Git and repository hygiene

| Trap | Rule |
|---|---|
| `git add -A` swept in editor folders (`.vscode/`) and a `Properties/Resources.Designer.cs` the WPF build regenerated | Stage explicit paths only. Before committing, restore a tracked generated file the build modified (`git checkout -- <file>`) |
| Another session's uncommitted work sat in the same working tree, and the agent's checkouts carried it into its branch | Run each migration from a clean clone or a `git worktree`. A wrapper refuses to start when tracked files have changes |
| An untracked change folder from another session was in the tree; `openspec validate` and the coverage gates read every open change folder | Refuse to start on untracked files under `openspec/changes/` |
| A delta was written against another open delta | Archive each change right after its merge request merges, before the next change starts |
| Stacked merge requests: a child merged into its parent's branch after the parent had merged, so its work never reached the main branch | Before merging, retarget each merge request to the main branch, then merge bottom up. Check after each merge that the commit is on the main branch |
| The wiki commit failed: "Author identity unknown" (no global git identity, none in the clone) | Read the repo's identity (`git config user.name`, `user.email`) and set it in the clone with `git -C <clone> config` before committing |
| Undoing a bad commit by rewriting history | Never rewrite pushed history. Fix it in a follow-up commit |

### Build and test

| Trap | Rule |
|---|---|
| A relative `EVIDENCE_DIR` resolved against the test host's folder | The harness resolves it against the repo root |
| Full-page screenshots resize the page and hide hover tooltips | Viewport screenshots with animations disabled |
| A capability whose requirements already hold in a browser | No delta: `skip_specs: true`, with the reason in the proposal. Prove it with e2e tests |
| A coverage gate was edited so that a failing check passed | Gates and harnesses are protected files. A gate fix is its own change |
{{#BLAZOR}}
| Someone running the web app (`dotnet run`) locks `bin/Debug`, and the build fails | Build and test the web app with `-c Release`. The e2e fixture starts the build of the same configuration |

### Blazor Server, bUnit and Playwright

| Trap | Rule |
|---|---|
| bUnit failed to dispose services that only support async disposal | Hold a `BunitContext` in the test class and dispose it in `IAsyncLifetime.DisposeAsync` |
| Blazor Server: a test read a value before the server had processed it | Prove the round trip first: an invalid value marks the field invalid, the valid value clears it |
| A modal overlay put a second copy of a field in the DOM, and an older e2e locator failed in Playwright strict mode | Scope locators: inside the dialog for the dialog, outside it for the main screen |
{{/BLAZOR}}
{{#MUDBLAZOR}}

### MudBlazor

| Trap | Rule |
|---|---|
| `MudTooltip` has no `role="tooltip"`, and several tooltips exist per page | Locate `.mud-tooltip.mud-popover-open` |
| `MudMenu` doesn't close on Escape | Close it with a click outside the menu |
| A `MudMenuItem` whose `OnClick` awaits a dialog keeps its menu open behind the dialog | Start the dialog without awaiting it |
| MudBlazor writes every bound value, even an invalid one | Buffer the text in the component and commit to the model only when the rule passes |
| An invalid field: MudBlazor marks several elements with `mud-input-error` | Assert `aria-invalid="true"` on the input and an empty `.mud-input-helper-text` |
| Two fields with the same label: one in a `MudDialog`, one on the main screen | Scope dialog locators to `.mud-dialog` |
| Charts | Plain HTML/CSS bars unless MudBlazor charts can show the same labels as the WPF chart |
{{/MUDBLAZOR}}

### Headless agent runs

Each rule is agent-neutral; the example is how the ExpenseIt run did it with Claude Code.

| Trap | Rule |
|---|---|
| Calls with pipes, shell loops or `X=$(...)` were blocked: every part of a compound command must match the allowlist | One plain command per call. Read and search with the agent's file tools, not pipelines |
| The pre-flight was a shell loop, got blocked, and the run went on without it | The pre-flight is one script and a gate: if it fails or can't run, the agent stops. The wrapper also runs it before starting the agent |
| The run was reported a success although 12 calls were blocked, gates among them | The wrapper judges the run itself (a verdict): a blocked gate command, a changed protected file, or a removed requirement or scenario fails the run, whatever the agent reported |
| The agent removed and re-added a requirement to drop a scenario that `openspec validate` protected | Removing a requirement or scenario is a stop condition, and the verdict checks the delta for it |
| Git Bash rewrote the prompt `/skill-name ...` into a Windows path | Turn off path conversion for the agent call (Claude Code: `MSYS_NO_PATHCONV=1`) |
| An unattended run had no spending limit and could not get an answer to a question | Cap each run (Claude Code: `--max-budget-usd`), deny the question tool (`AskUserQuestion`), and make a question a stop condition |
| The exact clone command (`git clone -q ...`) didn't match the allowlist pattern (`git clone ...`) | Allowlist each form the skill uses, and name the exact command in the skill |
| bash reads a script while it runs it; a checkout during the run swapped the wrapper on disk | Put the wrapper's body in a function, called on its last line together with `exit` |
| The agent cannot read its own token counter | The wrapper posts the cost from the agent's JSON result as a merge request comment. No cost figure in the MR description |
| The project rules lived only in a skill and a doc | Put them in `{{OPENSPEC_PREFIX}}openspec/config.yaml` (`context`, `rules`), so `openspec instructions` passes them to every artifact writer |
| Agents reached for `python`, which wasn't installed | Check which tools exist; use the ones that do (`node -e`, the agent's file tools) |

## 6. Merge requests, stacking and archive

- One change, one branch, one merge request. The branch name is the change name. The description links the change
  folder and the evidence, and lists the manual rows the reviewer walks by hand.
- Stacked changes: each merge request targets the previous change's branch. A person reviews the stack together and
  merges it bottom up: merge `{{DEFAULT_BRANCH}}` into the branch, retarget the merge request to `{{DEFAULT_BRANCH}}`,
  merge, and check that the commit is on `{{DEFAULT_BRANCH}}`. The agent never merges.
- A review fix in the middle of the stack: commit it on that branch, merge the branch upward into each branch above
  it, and push normally. Never rebase a pushed branch, never force-push.
- Archive (`openspec archive <change>`) right after the merge, oldest first, on its own branch and merge request.
- Evidence per merge request: one screenshot per e2e scenario (`<capability>--<scenario>.png`), the coverage report
  with counts per capability, the test summary of both apps, and the manual rows.
- CI (`.gitlab-ci.yml`): OpenSpec validation and the web jobs on a Linux runner, the WPF build and tests on a Windows
  runner.
'@

# ---------------------------------------------------------------------------------------------------------------
# Write
# ---------------------------------------------------------------------------------------------------------------

$agentsPath = Join-Path $OutDir 'AGENTS.md'
$playbookPath = Join-Path (Join-Path $OutDir 'docs') 'wpf-web-migration.md'

$existing = @($agentsPath, $playbookPath | Where-Object { Test-Path -LiteralPath $_ })
if ($existing.Count -gt 0 -and -not $Force) {
    [Console]::Error.WriteLine('Refusing to overwrite (use -Force):')
    foreach ($e in $existing) { [Console]::Error.WriteLine("  $e") }
    exit 1
}

$agents = Expand-Template $agentsTemplate
$playbook = Expand-Template $playbookTemplate

$utf8 = [Text.UTF8Encoding]::new($false)
[void][IO.Directory]::CreateDirectory((Split-Path -Parent $playbookPath))
[IO.File]::WriteAllText($agentsPath, $agents, $utf8)
[IO.File]::WriteAllText($playbookPath, $playbook, $utf8)

$lines = ($agents.TrimEnd("`n") -split "`n").Count
Write-Host "Wrote $agentsPath ($lines lines)"
Write-Host "Wrote $playbookPath"
Write-Host "WPF apps: $(($apps | ForEach-Object { $_.File }) -join ', '); tests: $(($tests | ForEach-Object { $_.File }) -join ', ')"
if ($lines -ge 150) { Write-Warning "AGENTS.md has $lines lines; keep it under 150." }
exit 0
