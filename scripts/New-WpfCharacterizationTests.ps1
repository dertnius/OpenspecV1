<#
.SYNOPSIS
    Scaffolds headless characterization tests for a WPF repo and checks the agent's work.

.DESCRIPTION
    Works on any WPF repo with OpenSpec specs. Draft (default) reads the specs in openspec/specs/ and finds the WPF
    app project: -AppProject, else docs/wpf-inventory.json (New-WpfSystemMd.ps1), else a scan for the one project with
    <UseWPF>true</UseWPF> and OutputType WinExe/Exe. docs/spec-trace.md (New-WpfBaselineSpecs.ps1) is optional: when
    present, its gap rows pre-set the Gap trait. It writes:

      <App>.Tests/<App>.Tests.csproj                  xUnit test project that references the WPF app
      <App>.Tests/Harness/WpfApp.cs, WpfCollection.cs  one STA Application per test process, no window shown
      <App>.Tests/Harness/HarnessSmokeTests.cs         the harness starts and loads the app's resources
      <App>.Tests/SpecCoverageTests.cs                 the gate: every scenario has a test or a matrix row
      <App>.Tests/<Capability>Tests.cs                 one Skip="FILL" fact per scenario, Gap trait set from the trace
      <App>.Tests/scenario-coverage.md                 one FILL row per scenario
      docs/characterization-testing.md                 the test-writing agent (any agent: "follow ...")
      .github/agents/test-writer.agent.md              the same agent as a GitHub Copilot custom agent
      scripts/New-WpfCharacterizationTests.ps1         a copy of this script, so the agent can run -Check

    Check (-Check): the gate the agent runs until it passes. No FILL and no Skip left in the tests, every matrix row
    automated or manual/web-only with a reason, every gap scenario of the trace pinned by a Gap=true test or a manual
    row, and `dotnet build -warnaserror` and `dotnet test` of the test project pass (the coverage gate included).

    Output files are UTF-8 without BOM, with LF line endings, without timestamps or absolute paths.
    Supports SDK-style apps on net6.0-windows or later.

    Exit codes: 0 done / check passed; 1 refused to overwrite (use -Force); 2 bad input; 3 check failed.

.PARAMETER Path
    Root of the WPF repo (it holds docs/wpf-inventory.json and docs/spec-trace.md).

.PARAMETER AppProject
    The WPF app's .csproj, relative to -Path. Needed only when the repo has several WPF application projects.

.PARAMETER Check
    Check the tests instead of writing the scaffold.

.PARAMETER Force
    Draft again over an existing scaffold. Existing test classes and filled matrix rows are kept; stubs and rows are
    added only for scenarios that have none. Harness, gate and csproj are written only when missing. The agent files
    are re-written.

.EXAMPLE
    pwsh ./scripts/New-WpfCharacterizationTests.ps1 -Path ~/src/orders-wpf

.EXAMPLE
    pwsh -NoProfile -File scripts/New-WpfCharacterizationTests.ps1 -Path . -Check
#>

#Requires -Version 7.2

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Path,
    [string] $AppProject,
    [switch] $Check,
    [switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------------------------------------------
# Helpers. Copied from New-WpfBaselineSpecs.ps1 (which copied them from New-WpfSystemMd.ps1); keep them in step.
# ---------------------------------------------------------------------------------------------------------------

function Write-Fail([string] $Message, [int] $Code) {
    [Console]::Error.WriteLine($Message)
    exit $Code
}

function Get-OrdinalSorted([string[]] $Items) {
    $a = @($Items | Where-Object { $_ } | Select-Object -Unique)
    [Array]::Sort($a, [StringComparer]::Ordinal)
    return , $a
}

function Get-Rel([string] $Root, [string] $Full) {
    [IO.Path]::GetRelativePath($Root, $Full).Replace('\', '/')
}

function Read-Text([string] $File) { return ([IO.File]::ReadAllText($File) -replace "`r`n?", "`n") }

$Utf8 = [Text.UTF8Encoding]::new($false)
function Write-Text([string] $File, [string] $Text) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($File))
    [IO.File]::WriteAllText($File, (($Text -replace "`r`n?", "`n").TrimEnd("`n") + "`n"), $Utf8)
}

function Format-Cell([string] $s) { if ($null -eq $s) { return '' } return $s.Replace('|', '\|').Trim() }

# Splits a Markdown table row on unescaped pipes.
function Split-Row([string] $Line) {
    $cells = [regex]::Split($Line.Trim().Trim('|'), '(?<!\\)\|')
    return , @($cells | ForEach-Object { $_.Replace('\|', '|').Trim() })
}

function Get-Prop($Obj, [string] $Name) {
    if ($null -ne $Obj -and $Obj.PSObject.Properties.Name -contains $Name) { return $Obj.$Name }
    return $null
}

# "expense-totals" -> "ExpenseTotals"; "Delete a row (Alt+C)" -> "DeleteARowAltC".
function ConvertTo-Pascal([string] $Text) {
    $words = [regex]::Matches($Text, '[A-Za-z0-9]+') | ForEach-Object { $_.Value }
    $s = -join ($words | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) })
    if (-not $s) { $s = 'Scenario' }
    if ($s -match '^\d') { $s = "S$s" }
    return $s
}

function ConvertTo-CsString([string] $s) { return $s.Replace('\', '\\').Replace('"', '\"') }

# ---------------------------------------------------------------------------------------------------------------
# Inputs
# ---------------------------------------------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $Path -PathType Container)) { Write-Fail "Path not found or not a folder: $Path" 2 }
$Root = (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\', '/')

# OpenSpec root: the repo itself or one folder down (same rule as New-WpfBaselineSpecs.ps1).
$OsBase = $null
if (Test-Path -LiteralPath (Join-Path $Root 'openspec/config.yaml')) { $OsBase = $Root }
else {
    $sub = Get-OrdinalSorted @(Get-ChildItem -LiteralPath $Root -Directory |
        Where-Object { -not $_.Name.StartsWith('.') -and (Test-Path -LiteralPath (Join-Path $_.FullName 'openspec/config.yaml')) } |
        ForEach-Object { $_.Name })
    if ($sub.Count -gt 0) { $OsBase = Join-Path $Root $sub[0] }
}
if (-not $OsBase) { Write-Fail "No OpenSpec root under $Root (no openspec/config.yaml here or one folder down)." 2 }
$SpecsDir = Join-Path $OsBase 'openspec/specs'
$specDirs = @(if (Test-Path -LiteralPath $SpecsDir) {
        Get-ChildItem -LiteralPath $SpecsDir -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'spec.md') } | ForEach-Object { $_.Name }
    })
if ($specDirs.Count -eq 0) { Write-Fail "openspec/specs/ has no specs. Draft the baseline (New-WpfBaselineSpecs.ps1) and archive add-baseline-specs first." 2 }
$specDirs = Get-OrdinalSorted $specDirs

$InvPath = Join-Path $Root 'docs/wpf-inventory.json'
$TracePath = Join-Path $Root 'docs/spec-trace.md'
$inv = $null
if (Test-Path -LiteralPath $InvPath) {
    $inv = Get-Content -LiteralPath $InvPath -Raw | ConvertFrom-Json
    if ((Get-Prop $inv 'schemaVersion') -ne 1) { Write-Fail 'docs/wpf-inventory.json has an unknown schemaVersion (expected 1). Regenerate it with New-WpfSystemMd.ps1.' 2 }
}

# Reads what the scaffold needs from one .csproj (the same fields as the inventory's projects).
function Read-Project([string] $Full) {
    $xml = Read-Text $Full
    $name = [IO.Path]::GetFileNameWithoutExtension($Full)
    $get = { param($tag, $default) if ($xml -match "<$tag>\s*([^<]+?)\s*</$tag>") { $Matches[1] } else { $default } }
    return [pscustomobject]@{
        file            = Get-Rel $Root $Full
        outputType      = & $get 'OutputType' 'Library'
        rootNamespace   = & $get 'RootNamespace' $name
        targetFramework = & $get 'TargetFrameworks?' (& $get 'TargetFrameworkVersion' '<tfm>')
        useWpf          = [bool]($xml -match '(?i)<UseWPF>\s*true\s*</UseWPF>')
        testFramework   = if ($xml -match 'Include="(xunit|NUnit|MSTest)') { $Matches[1] } else { $null }
    }
}

# The WPF app: -AppProject; else the inventory's WPF app project holding the startup file; else a scan of the repo.
if ($AppProject) {
    $full = if ([IO.Path]::IsPathRooted($AppProject)) { $AppProject } else { Join-Path $Root $AppProject }
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { Write-Fail "-AppProject not found: $AppProject" 2 }
    $app = Read-Project ([IO.Path]::GetFullPath($full))
}
else {
    $isApp = { param($p) $p -and $p.useWpf -and -not $p.testFramework -and $p.outputType -match '(?i)^(WinExe|Exe)$' }
    $apps = @(if ($inv) { @(Get-Prop $inv 'projects') | Where-Object { & $isApp $_ } }
        else {
            Get-ChildItem -LiteralPath $Root -Recurse -Filter *.csproj -File |
                Where-Object { $_.FullName -notmatch '[\\/](bin|obj|node_modules|\.git)[\\/]' } | Sort-Object FullName |
                ForEach-Object { Read-Project $_.FullName } | Where-Object { & $isApp $_ }
        })
    if ($apps.Count -eq 0) { Write-Fail 'No WPF application project found (UseWPF true, OutputType WinExe or Exe, not a test project). Pass -AppProject.' 2 }
    $startup = if ($inv) { Get-Prop $inv 'startup' } else { $null }
    $startFile = if ($startup) { Get-Prop $startup 'file' } else { $null }
    $app = $apps | Where-Object { $startFile -and $startFile.StartsWith(([IO.Path]::GetDirectoryName($_.file).Replace('\', '/') + '/').TrimStart('/')) } | Select-Object -First 1
    if (-not $app -and $apps.Count -gt 1) { Write-Fail "Several WPF application projects: $((@($apps) | ForEach-Object { $_.file }) -join ', '). Pass -AppProject." 2 }
    if (-not $app) { $app = $apps[0] }
}
$AppProj = Join-Path $Root $app.file
if (-not (Test-Path -LiteralPath $AppProj)) { Write-Fail "The app project $($app.file) does not exist. Regenerate the inventory or pass -AppProject." 2 }
$AppDir = [IO.Path]::GetDirectoryName($AppProj)
$Tfm = (($app.targetFramework -split ';')[0]).Trim()
if ($Tfm -notmatch '^net(\d+)\.\d+-windows') { Write-Fail "The app targets '$Tfm'. The scaffold supports SDK-style apps on net6.0-windows or later." 2 }
if ([int]$Matches[1] -lt 6) { Write-Fail "The app targets '$Tfm'. The scaffold supports net6.0-windows or later." 2 }

# The Application class: x:Class of the XAML file whose root element is <Application>.
$AppClass = $null
$xamls = @(Get-ChildItem -LiteralPath $AppDir -Recurse -Filter *.xaml -File |
    Where-Object { $_.FullName -notmatch '[\\/](bin|obj)[\\/]' } | Sort-Object FullName)
foreach ($x in $xamls) {
    $t = Read-Text $x.FullName
    $m = [regex]::Match($t, '<Application\b[^>]*\bx:Class\s*=\s*"([^"]+)"')
    if ($m.Success) { $AppClass = $m.Groups[1].Value; break }
}
if (-not $AppClass) { Write-Fail "No XAML file with an <Application x:Class=...> root under $(Get-Rel $Root $AppDir)." 2 }

$AppName = [IO.Path]::GetFileNameWithoutExtension($AppProj)
$TestName = "$AppName.Tests"
$TestDir = Join-Path ([IO.Path]::GetDirectoryName($AppDir)) $TestName
$TestRel = Get-Rel $Root $TestDir
# Tests live in "<app namespace>.Tests", so the app's types resolve without a using; RootNamespace can differ from the code.
$AppNs = if ($AppClass.Contains('.')) { $AppClass.Substring(0, $AppClass.LastIndexOf('.')) } else { $null }
$Ns = if ($AppNs) { "$AppNs.Tests" } else { "$($app.rootNamespace).Tests" }
$AppUsing = ''
$MatrixPath = Join-Path $TestDir 'scenario-coverage.md'
$DocPath = Join-Path $Root 'docs/characterization-testing.md'
$AgentPath = Join-Path $Root '.github/agents/test-writer.agent.md'
$ScriptCopy = Join-Path $Root 'scripts/New-WpfCharacterizationTests.ps1'
$CheckCmd = "pwsh -NoProfile -File scripts/New-WpfCharacterizationTests.ps1 -Path .$(if ($AppProject) { " -AppProject $($app.file)" }) -Check"

# ---------------------------------------------------------------------------------------------------------------
# Specs: capability -> scenarios with their GIVEN/WHEN/THEN lines
# ---------------------------------------------------------------------------------------------------------------

$caps = [System.Collections.Generic.List[object]]::new()
foreach ($id in $specDirs) {
    $lines = (Read-Text (Join-Path $SpecsDir "$id/spec.md")) -split "`n"
    $scenarios = [System.Collections.Generic.List[object]]::new()
    $req = $null; $cur = $null
    foreach ($l in $lines) {
        if ($l -match '^###\s+Requirement:\s*(.+?)\s*$') { $req = $Matches[1]; $cur = $null; continue }
        if ($l -match '^####\s+Scenario:\s*(.+?)\s*$') {
            $cur = [pscustomobject]@{ name = $Matches[1]; requirement = $req; steps = [System.Collections.Generic.List[string]]::new() }
            $scenarios.Add($cur); continue
        }
        if ($l -match '^#') { $cur = $null; continue }
        if ($cur -and $l -match '^\s*-\s+(.+)$') { $cur.steps.Add(($Matches[1] -replace '\*\*', '').Trim()) }
    }
    $caps.Add([pscustomobject]@{ id = $id; cls = (ConvertTo-Pascal $id) + 'Tests'; scenarios = $scenarios })
}

# Gap scenarios from the trace: rows "gap:N" whose Scenario names a scenario.
$gapScenarios = [ordered]@{}
$traceLines = if (Test-Path -LiteralPath $TracePath) { (Read-Text $TracePath) -split "`n" } else { @() }
foreach ($l in $traceLines) {
    if ($l -notmatch '^\|\s*`gap:(\d+)`') { continue }
    $c = Split-Row $l
    while ($c.Count -lt 6) { $c += '' }
    if (-not $c[2] -or -not $c[4] -or $c[2] -eq 'FILL' -or $c[4] -in @('FILL', 'n/a')) { continue }
    $gapScenarios["$($c[2]) / $($c[4])"] = "gap $($Matches[1])"
}

# ---------------------------------------------------------------------------------------------------------------
# Agent rules: one text, two entry points
# ---------------------------------------------------------------------------------------------------------------

$Role = 'You are the test writer. You pin the WPF app''s behavior as it is today, bugs included, with one headless characterization test per spec scenario. You never change the app, the specs or the scaffold''s harness and gate.'
$CoreRules = @(
    'One `[Fact]` per scenario, its `DisplayName` exactly `"<capability> / <Scenario heading>"`, as generated. Never rename one.'
    'Set the `Layer` trait: `model` when the scenario is decided by model or validation classes alone, `window` when it needs a view (construct it, never `Show()` it). Prefer `model`.'
    'Run every test body inside `WpfApp.Run(() => ...)` and reset shared state first, so tests do not leak into each other. Seed data the app ships goes into `Harness/Seed.cs` with a `Reset()` you write once.'
    'Assert the exact values the scenario names: numbers, texts, counts, enabled and visible states.'
    'A scenario that pins a known gap keeps `[Trait("Gap", "true")]` and asserts today''s (wrong) behavior. A test that fixes the gap is a later change, not yours.'
    'When a scenario cannot run headless (a real mouse, a printer, rendering, timing), delete its `[Fact]` and mark its row `manual` with the reason. A scenario about the web app only is `web-only` with a reason.'
    'When the app contradicts a scenario, do not adapt the test, the spec or the app. Leave the row `FILL`, keep the test skipped, and add the scenario with what you saw under "Spec mismatches" below. A person decides.'
    'Update the scenario''s row in `scenario-coverage.md` to `automated: <layer>` once its test passes.'
)
$Never = @(
    'Never edit application code, `openspec/`, `docs/system.md`, `Harness/WpfApp.cs`, `Harness/WpfCollection.cs` or `SpecCoverageTests.cs`.'
    'Never launch the app or show a window; never add a NuGet package without asking.'
    'Never remove the `Gap` trait from a test, or remove `FILL` without doing the work it marks.'
)
$Loop = @(
    "Read the spec of one capability in ``openspec/specs/<capability>/spec.md``, then the app code behind it."
    "Fill that capability's tests in ``$TestRel/<Capability>Tests.cs`` (remove ``Skip = ""FILL""`` and the ``FILL`` layer) and its rows in ``$TestRel/scenario-coverage.md``."
    "Run ``dotnet test $TestRel`` until that capability's tests pass."
    "Run ``$CheckCmd`` and fix what it reports for that capability. Then go to the next one."
)
$Done = "Done means ``$CheckCmd`` exits 0. Then stop: a person reviews the merge request."

$Doc = @"
# Characterization testing agent

$Role

Run it with any agent: "follow docs/characterization-testing.md". In GitHub Copilot (VS Code, Copilot CLI, coding
agent) pick the custom agent ``test-writer`` (``.github/agents/test-writer.agent.md``), which follows this file.

## Inputs

1. ``openspec/specs/<capability>/spec.md``: the scenarios. Each one becomes a test or a matrix row.
2. ``$TestRel/``: the scaffold. One class per capability, one skipped ``[Fact]`` per scenario with its GIVEN/WHEN/THEN
   as comments, the harness in ``Harness/`` and the gate ``SpecCoverageTests``.
3. ``$TestRel/scenario-coverage.md``: one row per scenario, status ``FILL``.
4. ``docs/spec-trace.md`` and ``docs/system.md``, if the repo has them: which scenarios pin a known gap. A scenario
   that pins one and has no ``Gap`` trait yet gets ``[Trait("Gap", "true")]`` from you.

## Rules

$(($CoreRules | ForEach-Object { "- $_" }) -join "`n")

## Loop

$(($Loop | ForEach-Object -Begin { $n = 0 } -Process { $n++; "$n. $_" }) -join "`n")

## Done

$Done

## Never

$(($Never | ForEach-Object { "- $_" }) -join "`n")

## Example

``````csharp
[Fact(DisplayName = "order-totals / Total of the sample order")]
[Trait("Layer", "model")]
public void TotalOfTheSampleOrder()
{
    WpfApp.Run(() =>
    {
        // GIVEN the sample order holds two lines of 10 and 15
        var order = Seed.Reset();
        // THEN the total is 25
        Assert.Equal(25, order.Total);
    });
}
``````

## Spec mismatches

Scenarios the app contradicts. A person turns each into a spec change before its test is written.

- (none yet)
"@

$AgentDescription = 'Writes headless characterization tests for this WPF app, one per spec scenario, until New-WpfCharacterizationTests.ps1 -Check passes. Pins today''s behavior, gaps included; never changes the app or the specs.'
$AgentDoc = @"
---
name: test-writer
description: '$($AgentDescription.Replace("'", "''"))'
tools: ["read", "edit", "search", "execute"]
---

$Role

The full rules are in ``docs/characterization-testing.md``; read it first and follow it.

## Rules

$(($CoreRules | ForEach-Object { "- $_" }) -join "`n")

## Loop

$(($Loop | ForEach-Object -Begin { $n = 0 } -Process { $n++; "$n. $_" }) -join "`n")

## Done

$Done

## Never

$(($Never | ForEach-Object { "- $_" }) -join "`n")

The cloud coding agent needs Windows, the .NET SDK for ``$Tfm`` and ``pwsh`` 7.2+ to run ``-Check``.
"@

# ---------------------------------------------------------------------------------------------------------------
# Test source parsing (used by Check and by -Force)
# ---------------------------------------------------------------------------------------------------------------

# An attribute block: attribute lines (each may end in a // comment), blank lines allowed, then the member.
$FactRx = [regex]::new('(?<attrs>(?:[ \t]*\[[^\]\r\n]*\][ \t]*(?://[^\r\n]*)?\r?\n(?:[ \t]*\r?\n)*)+)[ \t]*(?:public|private|internal)\b')

function Get-TestFiles {
    if (-not (Test-Path -LiteralPath $TestDir)) { return @() }
    $skip = @('Harness', 'bin', 'obj') | ForEach-Object { (Join-Path $TestDir $_) + [IO.Path]::DirectorySeparatorChar }
    return @(Get-ChildItem -LiteralPath $TestDir -Recurse -Filter *.cs -File |
        Where-Object { $f = $_.FullName; -not ($skip | Where-Object { $f.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }) } |
        Sort-Object FullName | ForEach-Object { $_.FullName })
}

# Every [Fact(DisplayName = ...)] with its attribute block: name, skip, gap, layer, file, line.
function Get-Facts {
    $facts = [System.Collections.Generic.List[object]]::new()
    foreach ($f in Get-TestFiles) {
        $text = Read-Text $f
        foreach ($m in $FactRx.Matches($text)) {
            $attrs = $m.Groups['attrs'].Value
            $d = [regex]::Match($attrs, 'Fact\s*\((?<args>[^\]]*)\)')
            if (-not $d.Success) { continue }
            $n = [regex]::Match($d.Groups['args'].Value, 'DisplayName\s*=\s*"(?<n>(?:[^"\\]|\\.)*)"')
            if (-not $n.Success) { continue }
            $layer = [regex]::Match($attrs, 'Trait\(\s*"Layer"\s*,\s*"(?<l>[^"]*)"\s*\)')
            $facts.Add([pscustomobject]@{
                    name  = $n.Groups['n'].Value.Replace('\"', '"').Replace('\\', '\')
                    skip  = $d.Groups['args'].Value -match '\bSkip\s*='
                    gap   = $attrs -match 'Trait\(\s*"Gap"\s*,\s*"true"\s*\)'
                    layer = if ($layer.Success) { $layer.Groups['l'].Value } else { '' }
                    file  = Get-Rel $Root $f
                    line  = ($text.Substring(0, $m.Index) -split "`n").Count
                })
        }
    }
    return , $facts
}

# Matrix rows: key "capability / Scenario" -> status, reason, line.
function Read-Matrix {
    $rows = [ordered]@{}
    if (-not (Test-Path -LiteralPath $MatrixPath)) { return $rows }
    $lines = (Read-Text $MatrixPath) -split "`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($l -notmatch '^\|') { continue }
        $c = Split-Row $l
        if ($c.Count -lt 3 -or $c[0] -in @('Capability', '') -or $c[0] -match '^-+$') { continue }
        while ($c.Count -lt 4) { $c += '' }
        $rows["$($c[0]) / $($c[1])"] = [pscustomobject]@{ cap = $c[0]; scenario = $c[1]; status = $c[2]; reason = $c[3]; line = $i + 1 }
    }
    return $rows
}

# ---------------------------------------------------------------------------------------------------------------
# Check mode
# ---------------------------------------------------------------------------------------------------------------

if ($Check) {
    if (-not (Test-Path -LiteralPath $TestDir)) { Write-Fail "No test project at $TestRel. Run the draft step first." 2 }
    $fails = [System.Collections.Generic.List[string]]::new()

    # 1. No FILL left in the test sources (harness included) or the matrix.
    foreach ($f in @(Get-TestFiles) + @(Get-ChildItem -LiteralPath (Join-Path $TestDir 'Harness') -Filter *.cs -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })) {
        $ls = (Read-Text $f) -split "`n"
        $hits = @(for ($i = 0; $i -lt $ls.Count; $i++) { if ($ls[$i] -cmatch '\bFILL\b') { $i + 1 } })
        if ($hits.Count -gt 0) { $fails.Add("FILL: $(Get-Rel $Root $f): $($hits.Count) line(s), first at line $($hits[0])") }
    }

    # 2. Facts: no Skip, a known layer.
    $facts = Get-Facts
    foreach ($ft in $facts) {
        if ($ft.skip) { $fails.Add("Skipped: $($ft.name) ($($ft.file):$($ft.line))") }
        if ($ft.layer -notin @('model', 'window')) { $fails.Add("Layer '$($ft.layer)' is not model or window: $($ft.name) ($($ft.file):$($ft.line))") }
    }

    # 3. Matrix: every row automated, or manual/web-only with a reason.
    $matrix = Read-Matrix
    foreach ($r in $matrix.Values) {
        $where = "$TestRel/scenario-coverage.md:$($r.line)"
        if ($r.status -eq 'FILL') { $fails.Add("Matrix row is FILL: $($r.cap) / $($r.scenario) ($where)") }
        elseif ($r.status -in @('manual', 'web-only')) { if (-not $r.reason -or $r.reason -match '\bFILL\b') { $fails.Add("$($r.status) without a reason: $($r.cap) / $($r.scenario) ($where)") } }
        elseif ($r.status -notmatch '^automated:\s*\S') { $fails.Add("Unknown status '$($r.status)': $($r.cap) / $($r.scenario) ($where)") }
    }

    # 4. Gaps: every gap scenario of the trace has a Gap=true test or a manual row.
    foreach ($k in $gapScenarios.Keys) {
        $ft = $facts | Where-Object { $_.name -ceq $k } | Select-Object -First 1
        $row = if ($matrix.Contains($k)) { $matrix[$k] } else { $null }
        if ($ft -and -not $ft.gap) { $fails.Add("Pins $($gapScenarios[$k]) but has no Gap=true trait: $k ($($ft.file):$($ft.line))") }
        elseif (-not $ft -and -not ($row -and $row.status -eq 'manual')) { $fails.Add("Pins $($gapScenarios[$k]) but has neither a test nor a manual row: $k") }
    }

    # 5. Build and test. The coverage gate runs as part of the tests.
    $dotnet = (Get-Command dotnet -ErrorAction SilentlyContinue).Source
    if (-not $dotnet -and (Test-Path 'C:/Program Files/dotnet/dotnet.exe')) { $dotnet = 'C:/Program Files/dotnet/dotnet.exe' }
    if (-not $dotnet) { Write-Fail 'dotnet is not on PATH. Install the .NET SDK and try again.' 2 }
    $proj = Join-Path $TestDir "$TestName.csproj"
    $build = & $dotnet build $proj -warnaserror -nologo -v q 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) {
        $errs = @($build | Where-Object { $_ -match ': (error|warning) ' } | Select-Object -Unique)
        if ($errs.Count -eq 0) { $errs = @($build | Select-Object -Last 10) }
        foreach ($e in $errs) { $fails.Add("Build: $($e.Replace($Root, '').TrimStart('\', '/'))") }
    }
    else {
        $resDir = Join-Path ([IO.Path]::GetTempPath()) ("wpf-chartests-" + [guid]::NewGuid().ToString('N'))
        & $dotnet test $proj --no-build --nologo --logger 'trx;LogFileName=check.trx' --results-directory $resDir 2>&1 | Out-Null
        $trx = Join-Path $resDir 'check.trx'
        if (Test-Path -LiteralPath $trx) {
            [xml]$x = Get-Content -LiteralPath $trx -Raw
            $nsm = [Xml.XmlNamespaceManager]::new($x.NameTable); $nsm.AddNamespace('t', $x.DocumentElement.NamespaceURI)
            foreach ($r in $x.SelectNodes('//t:UnitTestResult[@outcome="Failed"]', $nsm)) {
                $msg = $r.SelectSingleNode('t:Output/t:ErrorInfo/t:Message', $nsm)
                $first = if ($msg) { (($msg.InnerText -split "`n") | Where-Object { $_.Trim() } | Select-Object -First 4) -join ' | ' } else { '' }
                $fails.Add("Test failed: $($r.testName): $first")
            }
        }
        elseif ($LASTEXITCODE -ne 0) { $fails.Add("dotnet test failed (exit $LASTEXITCODE) without a result file.") }
        Remove-Item -LiteralPath $resDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    $total = @($caps | ForEach-Object { $_.scenarios }).Count
    if ($fails.Count -gt 0) {
        Write-Host "Check failed: $($fails.Count) problem(s)."
        $fails | ForEach-Object { Write-Host "  $_" }
        exit 3
    }
    $auto = @($matrix.Values | Where-Object { $_.status -like 'automated*' }).Count
    $man = @($matrix.Values | Where-Object { $_.status -eq 'manual' }).Count
    Write-Host "Check passed: $total scenarios, $auto automated, $man manual, $($gapScenarios.Count) gap scenario(s) pinned."
    exit 0
}

# ---------------------------------------------------------------------------------------------------------------
# Draft mode
# ---------------------------------------------------------------------------------------------------------------

$existing = @(@($TestDir, $DocPath, $AgentPath) | Where-Object { Test-Path -LiteralPath $_ })
if ($existing.Count -gt 0 -and -not $Force) {
    Write-Fail "Refusing to overwrite: $((@($existing) | ForEach-Object { Get-Rel $Root $_ }) -join ', '). Use -Force to add missing stubs and rows." 1
}

$AppRef = [IO.Path]::GetRelativePath($TestDir, $AppProj).Replace('/', '\')

function Expand-Template([string] $T) {
    return $T.Replace('{{Ns}}', $Ns).Replace('{{AppClass}}', $AppClass).Replace('{{AppUsing}}', $AppUsing).
    Replace('{{Tfm}}', $Tfm).Replace('{{AppRef}}', $AppRef).Replace('{{TestName}}', $TestName).Replace('{{AppName}}', $AppName)
}

# Written only when missing: nothing in them is app-specific beyond the tokens.
$fixed = [ordered]@{
    "$TestName.csproj"             = @'
<Project Sdk="Microsoft.NET.Sdk">

  <PropertyGroup>
    <TargetFramework>{{Tfm}}</TargetFramework>
    <UseWPF>true</UseWPF>
    <Nullable>disable</Nullable>
    <IsPackable>false</IsPackable>
    <IsTestProject>true</IsTestProject>
    <RootNamespace>{{Ns}}</RootNamespace>
  </PropertyGroup>

  <ItemGroup>
    <ProjectReference Include="{{AppRef}}" />
  </ItemGroup>

  <ItemGroup>
    <PackageReference Include="Microsoft.NET.Test.Sdk" Version="18.12.0" />
    <PackageReference Include="xunit" Version="2.9.3" />
    <PackageReference Include="xunit.runner.visualstudio" Version="4.0.2">
      <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
      <PrivateAssets>all</PrivateAssets>
    </PackageReference>
  </ItemGroup>

</Project>
'@
    'Harness/WpfApp.cs'            = @'
using System;
using System.Runtime.ExceptionServices;
using System.Threading;
using System.Windows;
using System.Windows.Threading;

namespace {{Ns}}.Harness;

/// <summary>
///     One WPF <see cref="Application" /> per test process, running on its own STA thread.
///     The app loads its resources through InitializeComponent but never calls Run, so StartupUri is ignored and no
///     window is shown. Generated by New-WpfCharacterizationTests.ps1; do not edit.
/// </summary>
public static class WpfApp
{
    private static readonly Lazy<Dispatcher> UiDispatcher = new Lazy<Dispatcher>(Start, LazyThreadSafetyMode.ExecutionAndPublication);

    public static Dispatcher Dispatcher => UiDispatcher.Value;

    /// <summary>Runs <paramref name="action" /> on the UI thread and rethrows its exception, keeping the stack.</summary>
    public static void Run(Action action)
    {
        Run<object>(() =>
        {
            action();
            return null;
        });
    }

    /// <summary>Runs <paramref name="func" /> on the UI thread and returns its result.</summary>
    public static T Run<T>(Func<T> func)
    {
        ExceptionDispatchInfo error = null;
        var result = Dispatcher.Invoke(() =>
        {
            try
            {
                return func();
            }
            catch (Exception ex)
            {
                error = ExceptionDispatchInfo.Capture(ex);
                return default;
            }
        });
        error?.Throw();
        return result;
    }

    /// <summary>
    ///     Lets queued dispatcher work (bindings, Loaded-priority callbacks, layout) finish.
    ///     Call it on the UI thread, from inside <see cref="Run" />.
    /// </summary>
    public static void DoEvents()
    {
        var frame = new DispatcherFrame();
        Dispatcher.CurrentDispatcher.BeginInvoke(DispatcherPriority.ContextIdle, new Action(() => frame.Continue = false));
        Dispatcher.PushFrame(frame);
    }

    private static Dispatcher Start()
    {
        Dispatcher dispatcher = null;
        Exception startError = null;
        using var ready = new ManualResetEventSlim();

        var thread = new Thread(() =>
        {
            try
            {
                dispatcher = Dispatcher.CurrentDispatcher;
                var app = new global::{{AppClass}} { ShutdownMode = ShutdownMode.OnExplicitShutdown };
                app.InitializeComponent();
            }
            catch (Exception ex)
            {
                startError = ex;
            }
            finally
            {
                ready.Set();
            }

            Dispatcher.Run();
        })
        {
            IsBackground = true,
            Name = "WPF test UI thread"
        };
        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
        ready.Wait();

        if (startError != null)
        {
            throw new InvalidOperationException("The WPF test application failed to start.", startError);
        }

        return dispatcher;
    }
}
'@
    'Harness/WpfCollection.cs'     = @'
using Xunit;

namespace {{Ns}}.Harness;

/// <summary>
///     Every test that touches the shared WPF application or its resources joins this collection, so these tests never
///     run in parallel with each other. Usage: put <c>[Collection(WpfCollection.Name)]</c> on the test class.
/// </summary>
[CollectionDefinition(Name, DisableParallelization = true)]
public sealed class WpfCollection
{
    public const string Name = "WPF";
}
'@
    'Harness/HarnessSmokeTests.cs' = @'
using System.Windows;
using Xunit;

namespace {{Ns}}.Harness;

[Collection(WpfCollection.Name)]
public class HarnessSmokeTests
{
    [Fact]
    public void App_starts_headless_and_loads_its_resources()
    {
        WpfApp.Run(() =>
        {
            Assert.IsType<global::{{AppClass}}>(Application.Current);
        });
    }
}
'@
    'SpecCoverageTests.cs'         = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using Xunit;
using Xunit.Abstractions;

namespace {{Ns}};

/// <summary>
///     Keeps the specs, the tests and scenario-coverage.md in step, and writes scenario-coverage-report.md next to the
///     test assembly. Every "#### Scenario:" in openspec/specs (and in the spec deltas of open changes) must be either
///     automated (a [Fact] whose DisplayName is "capability / Scenario heading") or listed as manual or web-only in
///     scenario-coverage.md, never both and never neither. Generated by New-WpfCharacterizationTests.ps1; do not edit.
/// </summary>
public class SpecCoverageTests
{
    private const string TestProject = "{{TestName}}";
    private const string UiTestProject = "{{AppName}}.UiTests";
    private static readonly Regex ScenarioHeading = new Regex(@"^#### Scenario:\s*(.+?)\s*$");
    private static readonly Regex RequirementHeading = new Regex(@"^### Requirement:\s*(.+?)\s*$");
    private static readonly string[] LayerOrder = { "model", "window", "ui" };

    private readonly ITestOutputHelper _output;

    public SpecCoverageTests(ITestOutputHelper output)
    {
        _output = output;
    }

    [Fact]
    public void Every_spec_scenario_is_automated_or_marked_manual()
    {
        var openspec = FindUp(d => Directory.Exists(Path.Combine(d, "openspec", "specs")), "openspec/specs");
        var project = FindUp(d => File.Exists(Path.Combine(d, TestProject, TestProject + ".csproj")), TestProject);
        var changeDirs = OpenChangeSpecDirs(openspec).ToList();
        var removed = RemovedRequirements(changeDirs);
        var scenarios = ReadSpecScenarios(Path.Combine(openspec, "openspec", "specs"), removed)
            .Concat(changeDirs.SelectMany(d => ReadSpecScenarios(d, removed)))
            .Distinct(StringComparer.Ordinal)
            .ToList();
        var automated = AutomatedScenarios(Path.Combine(project, UiTestProject));
        var matrix = ReadMatrix(Path.Combine(project, TestProject, "scenario-coverage.md"));

        var problems = new List<string>();
        foreach (var scenario in scenarios)
        {
            var hasTest = automated.ContainsKey(scenario);
            matrix.TryGetValue(scenario, out var row);
            if (row == null)
            {
                problems.Add($"Not in scenario-coverage.md, or its row is not filled in: {scenario}");
            }
            else if (row.WebOnly || row.Manual)
            {
                var kind = row.WebOnly ? "web-only" : "manual";
                if (hasTest)
                {
                    problems.Add($"Marked {kind} but has a test: {scenario}");
                }
                else if (string.IsNullOrWhiteSpace(row.Reason))
                {
                    problems.Add($"Marked {kind} without a reason: {scenario}");
                }
            }
            else if (!hasTest)
            {
                problems.Add($"Marked automated but no test has this DisplayName: {scenario}");
            }
            else if (row.Layer != automated[scenario])
            {
                problems.Add($"Layer is '{row.Layer}' in the matrix but '{automated[scenario]}' on the test: {scenario}");
            }
        }

        problems.AddRange(automated.Keys.Except(scenarios).Select(s => $"Test names no spec scenario: {s}"));
        problems.AddRange(matrix.Keys.Except(scenarios).Select(s => $"Matrix row names no spec scenario: {s}"));

        WriteReport(scenarios, automated, matrix);

        Assert.True(problems.Count == 0,
            $"{problems.Count} coverage problem(s):{Environment.NewLine}" + string.Join(Environment.NewLine, problems));
    }

    private void WriteReport(List<string> scenarios, Dictionary<string, string> automated, Dictionary<string, MatrixRow> matrix)
    {
        var total = scenarios.Count(automated.ContainsKey);
        var manual = scenarios.Count(s => matrix.TryGetValue(s, out var r) && r.Manual);
        var webOnly = scenarios.Count(s => matrix.TryGetValue(s, out var r) && r.WebOnly);
        var gaps = GapScenarios();

        var sb = new StringBuilder();
        sb.AppendLine("# Scenario coverage report");
        sb.AppendLine();
        sb.AppendLine($"Scenarios: {scenarios.Count}. Automated: {total}. Manual: {manual}. Web only: {webOnly}. Pinned gaps: {gaps.Count}.");
        sb.AppendLine();
        sb.AppendLine("| Scenario | Status |");
        sb.AppendLine("|---|---|");
        foreach (var s in scenarios)
        {
            var status = automated.TryGetValue(s, out var layer)
                ? $"automated: {layer}{(gaps.Contains(s) ? " (gap)" : "")}"
                : matrix.TryGetValue(s, out var row) && (row.Manual || row.WebOnly)
                    ? $"{(row.WebOnly ? "web-only" : "manual")}: {row.Reason}"
                    : "**uncovered**";
            sb.AppendLine($"| {s} | {status} |");
        }

        var path = Path.Combine(AppContext.BaseDirectory, "scenario-coverage-report.md");
        File.WriteAllText(path, sb.ToString());
        _output.WriteLine($"Automated {total}/{scenarios.Count}, manual {manual}, web only {webOnly}. Report: {path}");
    }

    private static string FindUp(Func<string, bool> match, string what)
    {
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir != null; dir = dir.Parent)
        {
            if (match(dir.FullName))
            {
                return dir.FullName;
            }
        }

        throw new DirectoryNotFoundException($"No {what} above {AppContext.BaseDirectory}.");
    }

    private static IEnumerable<string> OpenChangeSpecDirs(string openspecBase)
    {
        var changes = Path.Combine(openspecBase, "openspec", "changes");
        if (!Directory.Exists(changes))
        {
            return Enumerable.Empty<string>();
        }

        return Directory.GetDirectories(changes)
            .Where(d => Path.GetFileName(d) != "archive")
            .OrderBy(d => d, StringComparer.Ordinal)
            .Select(d => Path.Combine(d, "specs"))
            .Where(Directory.Exists);
    }

    /// <summary>"capability / Scenario" for every scenario, skipping those under a requirement in <paramref name="removed" />.</summary>
    private static List<string> ReadSpecScenarios(string specsDir, HashSet<string> removed)
    {
        return Directory.GetDirectories(specsDir)
            .Where(d => File.Exists(Path.Combine(d, "spec.md")))
            .OrderBy(d => d, StringComparer.Ordinal)
            .SelectMany(dir =>
            {
                var capability = Path.GetFileName(dir);
                var result = new List<string>();
                string requirement = null;
                foreach (var line in File.ReadLines(Path.Combine(dir, "spec.md")))
                {
                    var req = RequirementHeading.Match(line);
                    if (req.Success)
                    {
                        requirement = req.Groups[1].Value;
                        continue;
                    }

                    var scenario = ScenarioHeading.Match(line);
                    if (scenario.Success && !removed.Contains($"{capability} / {requirement}"))
                    {
                        result.Add($"{capability} / {scenario.Groups[1].Value}");
                    }
                }

                return result;
            })
            .ToList();
    }

    /// <summary>"capability / Requirement" for each requirement under "## REMOVED Requirements" in an open change.</summary>
    private static HashSet<string> RemovedRequirements(IEnumerable<string> changeSpecDirs)
    {
        var removed = new HashSet<string>(StringComparer.Ordinal);
        foreach (var specFile in changeSpecDirs.SelectMany(d => Directory.GetFiles(d, "spec.md", SearchOption.AllDirectories)))
        {
            var capability = Path.GetFileName(Path.GetDirectoryName(specFile));
            var inRemoved = false;
            foreach (var line in File.ReadLines(specFile))
            {
                if (line.StartsWith("## ", StringComparison.Ordinal))
                {
                    inRemoved = line.Trim() == "## REMOVED Requirements";
                }
                else if (inRemoved && RequirementHeading.Match(line) is { Success: true } m)
                {
                    removed.Add($"{capability} / {m.Groups[1].Value}");
                }
            }
        }

        return removed;
    }

    private static IEnumerable<MethodInfo> FactMethods()
    {
        return typeof(SpecCoverageTests).Assembly.GetTypes()
            .SelectMany(t => t.GetMethods(BindingFlags.Instance | BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic))
            .Where(m => m.GetCustomAttribute<FactAttribute>() is { DisplayName: not null });
    }

    /// <summary>DisplayName → its layers: the Layer trait here, plus "ui" for each test of a UI test project, if any.</summary>
    private static Dictionary<string, string> AutomatedScenarios(string uiTestDir)
    {
        var layers = new Dictionary<string, List<string>>(StringComparer.Ordinal);
        foreach (var method in FactMethods())
        {
            var name = method.GetCustomAttribute<FactAttribute>().DisplayName;
            var layer = Traits(method).Where(t => t.Name == "Layer").Select(t => t.Value).FirstOrDefault() ?? "(no Layer trait)";
            if (!layers.TryAdd(name, new List<string> { layer }))
            {
                throw new InvalidOperationException($"Two tests share the DisplayName '{name}'.");
            }
        }

        foreach (var (name, _) in UiTests(uiTestDir))
        {
            if (!layers.TryGetValue(name, out var list))
            {
                layers[name] = list = new List<string>();
            }

            list.Add("ui");
        }

        return layers.ToDictionary(p => p.Key, p => CanonicalLayers(p.Value), StringComparer.Ordinal);
    }

    private static HashSet<string> GapScenarios()
    {
        return FactMethods()
            .Where(m => Traits(m).Any(t => t.Name == "Gap" && t.Value == "true"))
            .Select(m => m.GetCustomAttribute<FactAttribute>().DisplayName)
            .ToHashSet(StringComparer.Ordinal);
    }

    private static readonly Regex UiFact = new Regex(
        @"\[(?:Xunit\.)?Fact\(DisplayName\s*=\s*""(?<name>[^""]+)""\)\](?<attrs>(?:\s*\[[^\]]*\])*)", RegexOptions.Compiled);

    /// <summary>Tests of a UI test project next to this one (layer "ui"), read from source. Harness/, bin/ and obj/ are skipped.</summary>
    private static IEnumerable<(string Name, bool Gap)> UiTests(string dir)
    {
        if (!Directory.Exists(dir))
        {
            return Enumerable.Empty<(string, bool)>();
        }

        var skip = new[] { "Harness", "bin", "obj" }.Select(s => Path.Combine(dir, s) + Path.DirectorySeparatorChar).ToArray();
        return Directory.GetFiles(dir, "*.cs", SearchOption.AllDirectories)
            .Where(f => !skip.Any(s => f.StartsWith(s, StringComparison.OrdinalIgnoreCase)))
            .SelectMany(f => UiFact.Matches(File.ReadAllText(f)))
            .Select(m => (m.Groups["name"].Value, Regex.IsMatch(m.Groups["attrs"].Value, @"Trait\(\s*""Gap""\s*,\s*""true""\s*\)")))
            .ToList();
    }

    /// <summary>"ui, window" and "window, ui" both become "window, ui"; unknown layers sort last.</summary>
    private static string CanonicalLayers(IEnumerable<string> layers)
    {
        return string.Join(", ", layers.Select(l => l.Trim()).Where(l => l.Length > 0).Distinct()
            .OrderBy(l => Array.IndexOf(LayerOrder, l) is var i && i >= 0 ? i : LayerOrder.Length)
            .ThenBy(l => l, StringComparer.Ordinal));
    }

    private static IEnumerable<(string Name, string Value)> Traits(MethodInfo method)
    {
        return method.GetCustomAttributesData()
            .Concat(method.DeclaringType!.GetCustomAttributesData())
            .Where(a => a.AttributeType == typeof(TraitAttribute))
            .Select(a => ((string)a.ConstructorArguments[0].Value, (string)a.ConstructorArguments[1].Value));
    }

    /// <summary>
    ///     Reads rows "| capability | Scenario | automated: model | |", "| capability | Scenario | manual | reason |" or
    ///     "| capability | Scenario | web-only | reason |". Rows not filled in are skipped, so their scenarios count as missing.
    /// </summary>
    private static Dictionary<string, MatrixRow> ReadMatrix(string path)
    {
        var rows = new Dictionary<string, MatrixRow>(StringComparer.Ordinal);
        foreach (var line in File.ReadLines(path))
        {
            var cells = line.Split('|').Select(c => c.Trim()).ToArray();
            if (cells.Length < 6 || !(cells[3].StartsWith("automated", StringComparison.Ordinal) || cells[3] == "manual" || cells[3] == "web-only"))
            {
                continue;
            }

            var key = $"{cells[1]} / {cells[2]}";
            var manual = cells[3] == "manual";
            var webOnly = cells[3] == "web-only";
            var layer = manual || webOnly ? null : CanonicalLayers(cells[3].Substring("automated".Length).TrimStart(':', ' ').Split(','));
            if (!rows.TryAdd(key, new MatrixRow(manual, layer, cells[4], webOnly)))
            {
                throw new InvalidOperationException($"Duplicate row in scenario-coverage.md: {key}");
            }
        }

        return rows;
    }

    private sealed record MatrixRow(bool Manual, string Layer, string Reason, bool WebOnly);
}
'@
}

$written = [System.Collections.Generic.List[string]]::new()
foreach ($k in $fixed.Keys) {
    $f = Join-Path $TestDir $k
    if (Test-Path -LiteralPath $f) { continue }
    Write-Text $f (Expand-Template $fixed[$k])
    $written.Add("$TestRel/$k")
}

# One stub per scenario. GIVEN/WHEN/THEN become comments.
function Get-Stub($Cap, $Sc, [hashtable] $Used) {
    $method = ConvertTo-Pascal $Sc.name
    $base = $method; $i = 2
    while ($Used.ContainsKey($method)) { $method = "$base$i"; $i++ }
    $Used[$method] = $true
    $key = "$($Cap.id) / $($Sc.name)"
    $gap = if ($gapScenarios.Contains($key)) { "    [Trait(""Gap"", ""true"")] // $($gapScenarios[$key]) in docs/system.md`n" } else { '' }
    $steps = if ($Sc.steps.Count -gt 0) { ($Sc.steps | ForEach-Object { "            // $_" }) -join "`n" } else { '            // (the scenario has no steps)' }
    return @"
    // Requirement: $($Sc.requirement)
    [Fact(DisplayName = "$(ConvertTo-CsString $key)", Skip = "FILL")]
    [Trait("Layer", "FILL")]
$gap    public void $method()
    {
        WpfApp.Run(() =>
        {
$steps
            Assert.Fail("FILL");
        });
    }
"@
}

$facts = Get-Facts
$known = @{}; foreach ($ft in $facts) { $known[$ft.name] = $true }
# A scenario already settled in the matrix (manual, web-only, or automated in another project) gets no stub.
foreach ($r in (Read-Matrix).Values) { if ($r.status -ne 'FILL') { $known["$($r.cap) / $($r.scenario)"] = $true } }
$added = 0
foreach ($c in $caps) {
    $f = Join-Path $TestDir "$($c.cls).cs"
    $missing = @($c.scenarios | Where-Object { -not $known.ContainsKey("$($c.id) / $($_.name)") })
    if ($missing.Count -eq 0) { continue }
    if (Test-Path -LiteralPath $f) {
        # -Force on an existing class: append stubs before its last closing brace.
        $text = Read-Text $f
        $used = @{}; foreach ($m in [regex]::Matches($text, '\bvoid\s+(\w+)\s*\(')) { $used[$m.Groups[1].Value] = $true }
        $stubs = ($missing | ForEach-Object { Get-Stub $c $_ $used }) -join "`n`n"
        $at = $text.TrimEnd().LastIndexOf('}')
        Write-Text $f ($text.Substring(0, $at).TrimEnd() + "`n`n" + $stubs + "`n}`n")
    }
    else {
        $used = @{}
        $stubs = ($missing | ForEach-Object { Get-Stub $c $_ $used }) -join "`n`n"
        Write-Text $f @"
using $Ns.Harness;
using Xunit;
$AppUsing
namespace $Ns;

/// <summary>Characterization tests for openspec/specs/$($c.id)/spec.md, one per scenario.</summary>
[Collection(WpfCollection.Name)]
public class $($c.cls)
{
$stubs
}
"@
    }
    $added += $missing.Count
    $written.Add("$TestRel/$($c.cls).cs")
}

# Matrix: filled rows are kept by key; new scenarios get FILL rows; rows of scenarios that no longer exist are dropped.
$old = Read-Matrix
$rows = foreach ($c in $caps) {
    foreach ($s in $c.scenarios) {
        $k = "$($c.id) / $($s.name)"
        $status = 'FILL'; $reason = ''
        if ($old.Contains($k) -and $old[$k].status -ne 'FILL') { $status = $old[$k].status; $reason = $old[$k].reason }
        ("| $(Format-Cell $c.id) | $(Format-Cell $s.name) | $(Format-Cell $status) | $(Format-Cell $reason) |").Replace('|  |', '| |')
    }
}
Write-Text $MatrixPath @"
# Scenario coverage

Every ``#### Scenario:`` in ``openspec/specs/`` has one row here. ``SpecCoverageTests`` fails when this table, the specs
and the tests disagree. Generated by ``New-WpfCharacterizationTests.ps1``; the test writer replaces each ``FILL``.

- ``automated: model`` or ``automated: window``: a ``[Fact]`` named ``"<capability> / <Scenario>"`` covers it, with that
  ``Layer`` trait. A scenario also tested by a UI test project lists both layers: ``automated: window, ui``.
- ``manual``: walk it by hand. The reason says why it can't run headless.
- ``web-only``: the scenario describes only the web app and is tested there. The reason says so.

| Capability | Scenario | Status | Reason |
|---|---|---|---|
$($rows -join "`n")
"@
$written.Add("$TestRel/scenario-coverage.md")

Write-Text $DocPath $Doc
Write-Text $AgentPath $AgentDoc
$self = $PSCommandPath
if ([IO.Path]::GetFullPath($self) -ne [IO.Path]::GetFullPath($ScriptCopy)) { Write-Text $ScriptCopy (Read-Text $self) }

$scCount = @($caps | ForEach-Object { $_.scenarios }).Count
Write-Host "Tests: $TestRel ($($caps.Count) capabilities, $scCount scenarios, $added new stub(s), $($gapScenarios.Count) gap scenario(s))"
Write-Host "App: $($app.file) ($AppClass, $Tfm)"
Write-Host 'Agent: docs/characterization-testing.md, .github/agents/test-writer.agent.md'
Write-Host "Next: add $TestRel to the solution, let the agent follow docs/characterization-testing.md (or: copilot --agent test-writer), then run: $CheckCmd"
exit 0
