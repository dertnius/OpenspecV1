<#
.SYNOPSIS
    Scaffolds OpenSpec baseline specs for a WPF repo and checks the agent's draft.

.DESCRIPTION
    Draft (default): reads the filled docs/system.md and docs/wpf-inventory.json (from New-WpfSystemMd.ps1), creates
    an OpenSpec change through `openspec new change`, and writes:

      openspec/changes/<change>/proposal.md, tasks.md     the baseline change
      openspec/changes/<change>/specs/<cap>/spec.md       one skeleton per capability, with FILL holes
      docs/spec-trace.md                                  inventory item -> capability -> requirement -> scenario
      docs/spec-drafting.md                               the spec-drafting agent (any agent: "follow ...")
      .github/agents/spec-drafter.agent.md                the same agent as a GitHub Copilot custom agent
      scripts/New-WpfBaselineSpecs.ps1                    a copy of this script, so the agent can run -Check

    Check (-Check): the gate the agent runs until it passes. No FILL left, every inventory item and gap traced to a
    requirement and scenario that exist, every capability specified, no implementation names in requirements, and
    `openspec validate <change> --strict` passes.

    Output files are UTF-8 without BOM, with LF line endings, without timestamps or absolute paths.

    Exit codes: 0 done / check passed; 1 refused to overwrite (use -Force); 2 bad input; 3 check failed.

.PARAMETER Path
    Root of the WPF repo (it holds docs/system.md and docs/wpf-inventory.json).

.PARAMETER Change
    Name of the OpenSpec change to create or check. Default: add-baseline-specs.

.PARAMETER Check
    Check the drafted specs instead of writing the scaffold.

.PARAMETER Force
    Draft again over an existing scaffold. Trace answers are kept by item key; spec files are re-created only while
    they still hold FILL; proposal.md and tasks.md are kept.

.EXAMPLE
    pwsh ./scripts/New-WpfBaselineSpecs.ps1 -Path ~/src/orders-wpf

.EXAMPLE
    pwsh -NoProfile -File scripts/New-WpfBaselineSpecs.ps1 -Path . -Check
#>

#Requires -Version 7.2

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Path,
    [string] $Change = 'add-baseline-specs',
    [switch] $Check,
    [switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------------------------------------------
# Helpers. The ordinal sort, relative paths and the writer are copied from New-WpfSystemMd.ps1 (which copied them
# from New-WpfMigrationAgentsMd.ps1), so that each script stays one file to copy into a repo. Keep them in step.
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

# ---------------------------------------------------------------------------------------------------------------
# Inputs
# ---------------------------------------------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $Path -PathType Container)) { Write-Fail "Path not found or not a folder: $Path" 2 }
$Root = (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\', '/')

# OpenSpec root: the repo itself or one folder down (same rule as New-WpfMigrationAgentsMd.ps1).
$OsBase = $null
if (Test-Path -LiteralPath (Join-Path $Root 'openspec/config.yaml')) { $OsBase = $Root }
else {
    $sub = Get-OrdinalSorted @(Get-ChildItem -LiteralPath $Root -Directory |
        Where-Object { -not $_.Name.StartsWith('.') -and (Test-Path -LiteralPath (Join-Path $_.FullName 'openspec/config.yaml')) } |
        ForEach-Object { $_.Name })
    if ($sub.Count -gt 0) { $OsBase = Join-Path $Root $sub[0] }
}
if (-not $OsBase) { Write-Fail "No OpenSpec root under $Root (no openspec/config.yaml here or one folder down). Run 'openspec init' first." 2 }
if (-not (Get-Command openspec -ErrorAction SilentlyContinue)) { Write-Fail "The openspec CLI is not on PATH. Install it (npm i -g @fission-ai/openspec) and try again." 2 }

$InvPath = Join-Path $Root 'docs/wpf-inventory.json'
$SysPath = Join-Path $Root 'docs/system.md'
if (-not (Test-Path -LiteralPath $InvPath)) { Write-Fail "Missing docs/wpf-inventory.json. Run New-WpfSystemMd.ps1 -Path <repo> first." 2 }
$inv = Get-Content -LiteralPath $InvPath -Raw | ConvertFrom-Json
if (-not ($inv.PSObject.Properties.Name -contains 'schemaVersion') -or $inv.schemaVersion -ne 1) {
    Write-Fail "docs/wpf-inventory.json has an unknown schemaVersion (expected 1). Regenerate it with New-WpfSystemMd.ps1." 2
}
if (-not (Test-Path -LiteralPath $SysPath)) { Write-Fail 'Missing docs/system.md. Run New-WpfSystemMd.ps1 and its fill step first.' 2 }
$sysLines = (Read-Text $SysPath) -split "`n"
for ($i = 0; $i -lt $sysLines.Count; $i++) {
    if ($sysLines[$i] -match 'FILL:') { Write-Fail "docs/system.md still has a FILL hole at line $($i + 1). Finish the fill step (docs/system-md-fill.md) first." 2 }
}

$ChangeDir = Join-Path $OsBase "openspec/changes/$Change"
$TracePath = Join-Path $Root 'docs/spec-trace.md'
$DraftDocPath = Join-Path $Root 'docs/spec-drafting.md'
$AgentPath = Join-Path $Root '.github/agents/spec-drafter.agent.md'
$ScriptCopy = Join-Path $Root 'scripts/New-WpfBaselineSpecs.ps1'
$OsPrefix = if ($OsBase -eq $Root) { '' } else { (Get-Rel $Root $OsBase) + '/' }
$CheckCmd = "pwsh -NoProfile -File scripts/New-WpfBaselineSpecs.ps1 -Path .$(if ($Change -ne 'add-baseline-specs') { " -Change $Change" }) -Check"

# ---------------------------------------------------------------------------------------------------------------
# docs/system.md: capability map, per-capability notes, gaps
# ---------------------------------------------------------------------------------------------------------------

$caps = [System.Collections.Generic.List[object]]::new()
$inMap = $false
for ($i = 0; $i -lt $sysLines.Count; $i++) {
    $l = $sysLines[$i]
    if ($l -match '^##\s+Capability map') { $inMap = $true; continue }
    if ($inMap -and $l -match '^##\s') { break }
    if (-not $inMap -or $l -notmatch '^\|') { continue }
    $cells = Split-Row $l
    if ($cells.Count -lt 2 -or $cells[1] -notmatch '`') { continue }   # header and separator rows
    if ($cells[1] -match '~~') { continue }                              # retired capability
    if ($cells[1] -match '\(candidate\)') { Write-Fail "docs/system.md line $($i + 1): '(candidate)' is still in the capability map. Finish the fill step first." 2 }
    $m = [regex]::Match($cells[1], '^`([a-z][a-z0-9-]*)`$')
    if (-not $m.Success) { Write-Fail "docs/system.md line $($i + 1): cannot read a capability ID from '$($cells[1])' (expected one backticked kebab-case ID)." 2 }
    $sources = if ($cells.Count -ge 4) { @([regex]::Matches($cells[3], '`([^`]+)`') | ForEach-Object { $_.Groups[1].Value }) } else { @() }
    $caps.Add([pscustomobject]@{ id = $m.Groups[1].Value; summary = if ($cells.Count -ge 3) { $cells[2] } else { '' }; sources = $sources; notes = @() })
}
if ($caps.Count -eq 0) { Write-Fail 'docs/system.md has no capability map rows (a "## Capability map" table with backticked IDs).' 2 }
$capIds = @($caps | ForEach-Object { $_.id })

# Notes: the lines under "### N. `id`" up to the next heading.
$current = $null
foreach ($l in $sysLines) {
    if ($l -match '^#{1,3}\s') {
        $current = $null
        $h = [regex]::Match($l, '^###\s+\d+\.\s+`([a-z][a-z0-9-]*)`')
        if ($h.Success -and $l -notmatch '~~') { $current = $caps | Where-Object { $_.id -eq $h.Groups[1].Value } | Select-Object -First 1 }
        continue
    }
    if ($current -and $l.Trim()) { $current.notes = @($current.notes) + $l }
}

# Gaps: numbered items under the "## Gaps" heading; struck-through items are resolved.
$gaps = [System.Collections.Generic.List[object]]::new()
$inGaps = $false
foreach ($l in $sysLines) {
    if ($l -match '^##\s+Gaps') { $inGaps = $true; continue }
    if ($inGaps -and $l -match '^##\s') { break }
    if (-not $inGaps) { continue }
    $g = [regex]::Match($l, '^(\d+)\.\s+(.*)$')
    if (-not $g.Success) { continue }
    if ($g.Groups[2].Value.TrimStart().StartsWith('~~')) { continue }
    $title = $g.Groups[2].Value
    $b = [regex]::Match($title, '^\*\*(.+?)\*\*')
    if ($b.Success) { $title = $b.Groups[1].Value }
    $gaps.Add([pscustomobject]@{ n = [int]$g.Groups[1].Value; title = $title.Trim() })
}

# ---------------------------------------------------------------------------------------------------------------
# Trace items from the inventory (stable keys)
# ---------------------------------------------------------------------------------------------------------------

function Get-Prop($Obj, [string] $Name) {
    if ($null -ne $Obj -and $Obj.PSObject.Properties.Name -contains $Name) { return $Obj.$Name }
    return $null
}

$items = [System.Collections.Generic.List[object]]::new()
function Add-Item([string] $Key, [string] $File, $Line) {
    $ev = if ($File) { if ($Line) { "$File`:$Line" } else { $File } } else { '-' }
    $items.Add([pscustomobject]@{ key = $Key; file = $File; evidence = $ev })
}
foreach ($v in @(Get-Prop $inv 'views')) { if ($v) { Add-Item "view:$($v.name)" $v.file $null } }
foreach ($c in @(Get-Prop $inv 'commands')) { if ($c) { Add-Item "command:$($c.name)" $c.file $c.line } }
foreach ($m in @(Get-Prop $inv 'menus')) { if ($m) { Add-Item "menu:$($m.view)/$($m.path)" $m.file $m.line } }
foreach ($r in @(Get-Prop $inv 'validationRules')) { if ($r) { Add-Item "rule:$($r.name)" $r.file $r.line } }
foreach ($d in @(Get-Prop $inv 'dataProviders')) { if ($d) { Add-Item "data:$($d.key)" $d.file $d.line } }
$seenAk = @{}
foreach ($a in @(Get-Prop $inv 'accessKeys')) {
    if (-not $a -or -not $a.duplicate) { continue }
    $k = "accesskey:$($a.view)/Alt+$($a.key)"
    if ($seenAk.ContainsKey($k)) { continue }
    $seenAk[$k] = $true
    Add-Item $k $a.file $a.line
}
foreach ($h in @(Get-Prop $inv 'gapHints')) { if ($h) { Add-Item "hint:$($h.kind):$($h.file):$($h.line)" $h.file $h.line } }
foreach ($g in $gaps) { Add-Item "gap:$($g.n)" $null $null; $items[$items.Count - 1].evidence = "system.md gap $($g.n): $($g.title)" }

# Pre-assign a capability when the evidence file matches a capability's main sources (first in map order wins).
function Test-SourceMatch([string] $File, [string] $Source) {
    if (-not $File -or -not $Source) { return $false }
    $s = $Source.Trim().Replace('\', '/').TrimStart('.', '/')
    if (-not $s -or $s -notmatch '[A-Za-z0-9]') { return $false }
    return ($File -like $s -or $File -like "*/$s")
}
function Get-CandidateCapabilities($Item) {
    return , @($caps | Where-Object { $c = $_; @($c.sources | Where-Object { Test-SourceMatch $Item.file $_ }).Count -gt 0 } | ForEach-Object { $_.id })
}
# Pre-assigned only when exactly one capability lists the evidence file; a shared file (App.xaml) stays FILL.
function Get-PreCapability($Item) {
    $cands = Get-CandidateCapabilities $Item
    if ($cands.Count -eq 1) { return $cands[0] }
    return 'FILL'
}

# ---------------------------------------------------------------------------------------------------------------
# Agent rules: one text, two entry points (docs/spec-drafting.md and the Copilot agent body)
# ---------------------------------------------------------------------------------------------------------------

$ChangeRel = "$($OsPrefix)openspec/changes/$Change"
$Role = 'You are the spec drafter. You turn `docs/system.md` into OpenSpec baseline specs: a behavior contract for the WPF app as it is today, gaps included. You never fix, improve or redesign behavior.'
$CoreRules = @(
    'Every requirement uses SHALL or MUST and has at least one `#### Scenario:` with **GIVEN** / **WHEN** / **THEN** bullets.'
    'Describe behavior only: what the user sees and does. No class, file, XAML element or method names, no layout or colors.'
    'A gap is written as today''s behavior, as a plain requirement. Do not fix it, soften it or mark it as a bug in the spec.'
    'Be exact where a test will check: seed values, messages, keys, sizes, which window opens and whether it is modal.'
    'Put text the user sees (titles, labels, messages) in double quotes, exactly as shown, even when it equals a class name; -Check does not lint quoted text.'
    'Scenario headings are unique within a spec and stable: tests are matched to them by name. Do not rename one later without a change.'
    'Place each requirement in the capability whose `docs/system.md` section describes it, not by the file it lives in. A pre-filled trace capability is a hint; correct it when the section says otherwise.'
    'For data shown in more than one place, state how each view reacts when an item is added, removed, edited and when a list is sorted.'
    'For each editable field, state what it accepts and what happens to the stored value when input is rejected.'
    'For a key whose effect depends on a mode (editing a cell or navigating), state the mode in the scenario.'
    'When a requirement says "every" or "all", list the elements or check each one in the code.'
    'Every testable SHALL clause gets a scenario; drop a clause you cannot illustrate.'
    'What the code does not settle goes to "## Open questions" in the change''s `proposal.md`, never into a guessed scenario. A documented framework default may be specified; behavior that depends on event-handler order or on rendering may not.'
    'Fictional sample data shipped in the app stays verbatim; replace only real people''s data (names, emails, numbers) with placeholders.'
)
$Never = @(
    'Never archive the change, write tests or application code, or run, build or launch the app.'
    'Never edit facts in `docs/system.md`; add a line to its "Inventory corrections" list instead.'
)
$Loop = @(
    "Read ``docs/system.md``, ``docs/wpf-inventory.json`` and ``docs/spec-trace.md``, then the evidence files the trace names."
    "Work one capability at a time, in the order of the capability map: replace the FILL skeleton in ``$ChangeRel/specs/<capability>/spec.md`` with its requirements."
    'Fill that capability''s rows in `docs/spec-trace.md`: Capability, the exact `### Requirement:` heading text, the exact `#### Scenario:` heading text. Use `n/a` in Requirement only with a reason in Note.'
    "Run ``$CheckCmd`` and fix every line it reports. Repeat until it exits 0."
    "Tick the capability's task in ``$ChangeRel/tasks.md`` once the check reports nothing for it."
)
$Done = "Done means ``$CheckCmd`` exits 0. Then stop: a person reviews the change and archives it, which creates the main specs."

$DraftDoc = @"
# Spec drafting agent

$Role

Run it with any agent: "follow docs/spec-drafting.md". In GitHub Copilot (VS Code, Copilot CLI, coding agent) pick the
custom agent ``spec-drafter`` (``.github/agents/spec-drafter.agent.md``), which follows this file.

## Inputs, in reading order

1. ``docs/system.md``: the capability map, one section per capability, the gaps.
2. ``docs/wpf-inventory.json``: every view, command, menu item, validation rule and data provider, with ``file:line``.
3. ``docs/spec-trace.md``: the checklist. One row per inventory item and per gap; you fill Requirement and Scenario.
4. The evidence files the trace names, and any other source file you need.
5. The change ``$ChangeRel/``: ``proposal.md``, ``tasks.md`` and one ``specs/<capability>/spec.md`` skeleton per capability.

## Rules

$(($CoreRules | ForEach-Object { "- $_" }) -join "`n")

## Loop

$(($Loop | ForEach-Object -Begin { $n = 0 } -Process { $n++; "$n. $_" }) -join "`n")

## Size

Aim for 3 to 8 requirements per capability and 1 to 3 scenarios per requirement. One requirement states one rule;
its scenarios are concrete examples with real values. Keep the spec readable: details beyond that belong in tests.

## Done

$Done

## Never

$(($Never | ForEach-Object { "- $_" }) -join "`n")

## Format of a spec delta

``````markdown
## ADDED Requirements

### Requirement: Total is the sum of costs
The report's total SHALL be the sum of the cost of all its line items.

#### Scenario: Total of seed data
- **GIVEN** the report holds the seed line items (12, 45, 90, 70, 60)
- **WHEN** the report dialog is opened
- **THEN** the total shows 277
``````
"@

$AgentDescription = 'Drafts OpenSpec baseline specs for this WPF app from docs/system.md and docs/wpf-inventory.json until New-WpfBaselineSpecs.ps1 -Check passes. Describes today''s behavior, gaps included; never fixes, tests or archives.'
$AgentDoc = @"
---
name: spec-drafter
description: '$($AgentDescription.Replace("'", "''"))'
tools: ["read", "edit", "search", "execute"]
---

$Role

The full rules are in ``docs/spec-drafting.md``; read it first and follow it.

## Rules

$(($CoreRules | ForEach-Object { "- $_" }) -join "`n")

## Loop

$(($Loop | ForEach-Object -Begin { $n = 0 } -Process { $n++; "$n. $_" }) -join "`n")

## Done

$Done

## Never

$(($Never | ForEach-Object { "- $_" }) -join "`n")

## Environment

``-Check`` needs ``pwsh`` 7.2+ and the ``openspec`` CLI. The Copilot coding agent runs on Linux: install both in the
repo's ``copilot-setup-steps.yml`` before you assign it this agent.
"@

# ---------------------------------------------------------------------------------------------------------------
# Spec parsing (used by -Check and -Force)
# ---------------------------------------------------------------------------------------------------------------

function Get-SpecModel([string] $File) {
    $reqs = [ordered]@{}
    $current = $null
    $inComment = $false
    $lines = (Read-Text $File) -split "`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($inComment) { if ($l -match '-->') { $inComment = $false }; continue }
        if ($l -match '^\s*<!--' -and $l -notmatch '-->') { $inComment = $true; continue }
        $r = [regex]::Match($l, '^###\s+Requirement:\s*(.+?)\s*$')
        if ($r.Success) { $current = $r.Groups[1].Value; $reqs[$current] = [System.Collections.Generic.List[string]]::new(); continue }
        $s = [regex]::Match($l, '^####\s+Scenario:\s*(.+?)\s*$')
        if ($s.Success -and $current) { $reqs[$current].Add($s.Groups[1].Value) }
    }
    return $reqs
}

function Read-Trace([string] $File) {
    $rows = [ordered]@{}
    if (-not (Test-Path -LiteralPath $File)) { return $rows }
    $lines = (Read-Text $File) -split "`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($l -notmatch '^\|\s*`') { continue }
        $c = Split-Row $l
        while ($c.Count -lt 6) { $c += '' }
        $key = $c[0].Trim('`')
        $rows[$key] = [pscustomobject]@{ key = $key; evidence = $c[1]; capability = $c[2]; requirement = $c[3]; scenario = $c[4]; note = $c[5]; line = $i + 1 }
    }
    return $rows
}

# ---------------------------------------------------------------------------------------------------------------
# Check mode
# ---------------------------------------------------------------------------------------------------------------

if ($Check) {
    if (-not (Test-Path -LiteralPath $ChangeDir)) { Write-Fail "No change '$Change' under $($OsPrefix)openspec/changes. Run the draft step first." 2 }
    $fails = [System.Collections.Generic.List[string]]::new()
    $notSpecified = [System.Collections.Generic.List[string]]::new()

    # 1. No FILL in the change's specs (trace rows are checked per item below).
    $specFiles = @(Get-ChildItem -LiteralPath (Join-Path $ChangeDir 'specs') -Recurse -Filter spec.md -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
    $specFiles = Get-OrdinalSorted $specFiles
    foreach ($f in $specFiles) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $ls = (Read-Text $f) -split "`n"
        for ($i = 0; $i -lt $ls.Count; $i++) { if ($ls[$i] -match '\bFILL\b') { $fails.Add("FILL left: $(Get-Rel $Root $f):$($i + 1)") } }
    }

    # 2. Every capability has a spec with requirements; every requirement has a scenario.
    $models = @{}
    foreach ($c in $caps) {
        $f = Join-Path $ChangeDir "specs/$($c.id)/spec.md"
        if (-not (Test-Path -LiteralPath $f)) { $fails.Add("No spec for capability $($c.id): $(Get-Rel $Root $f)"); continue }
        $models[$c.id] = Get-SpecModel $f
        if ($models[$c.id].Count -eq 0) { $fails.Add("Capability $($c.id) has no requirement") }
        foreach ($r in $models[$c.id].Keys) { if ($models[$c.id][$r].Count -eq 0) { $fails.Add("Requirement without a scenario in $($c.id): $r") } }
    }

    # 3. Every item has a valid trace row.
    $trace = Read-Trace $TracePath
    if (-not (Test-Path -LiteralPath $TracePath)) { $fails.Add('Missing docs/spec-trace.md') }
    foreach ($it in $items) {
        if (-not $trace.Contains($it.key)) { $fails.Add("No trace row for $($it.key)"); continue }
        $row = $trace[$it.key]
        if ($row.requirement -eq 'n/a') {
            if (-not $row.note) { $fails.Add("docs/spec-trace.md:$($row.line): $($it.key) is n/a without a reason in Note") }
            else { $notSpecified.Add("$($it.key): $($row.note)") }
            continue
        }
        if (@($row.capability, $row.requirement, $row.scenario) -match '^(FILL)?$') { $fails.Add("Trace row not filled: docs/spec-trace.md:$($row.line): $($it.key)"); continue }
        if ($capIds -notcontains $row.capability) { $fails.Add("docs/spec-trace.md:$($row.line): $($it.key) names an unknown capability '$($row.capability)'"); continue }
        $model = $models[$row.capability]
        if (-not $model) { continue }
        if (-not $model.Contains($row.requirement)) { $fails.Add("docs/spec-trace.md:$($row.line): $($it.key): no requirement '$($row.requirement)' in $($row.capability)"); continue }
        if (-not $model[$row.requirement].Contains($row.scenario)) { $fails.Add("docs/spec-trace.md:$($row.line): $($it.key): no scenario '$($row.scenario)' under '$($row.requirement)'") }
    }

    # 4. No implementation names in requirement and scenario text.
    $names = Get-OrdinalSorted @(
        @(Get-Prop $inv 'views') | ForEach-Object { if ($_) { $_.name } }
        @(Get-Prop $inv 'modelClasses') | ForEach-Object { if ($_) { $_.name } }
        @(Get-Prop $inv 'validationRules') | ForEach-Object { if ($_) { $_.name } }
    )
    $names = @($names | Where-Object { $_ -cmatch '^[A-Z][a-z0-9]+[A-Z]' })
    foreach ($f in $specFiles) {
        $ls = (Read-Text $f) -split "`n"
        $inComment = $false
        for ($i = 0; $i -lt $ls.Count; $i++) {
            $l = $ls[$i]
            if ($inComment) { if ($l -match '-->') { $inComment = $false }; continue }
            if ($l -match '^\s*<!--') { if ($l -notmatch '-->') { $inComment = $true }; continue }
            # Text in double quotes is what the user sees (a title, a message); it may equal a class name.
            $bare = [regex]::Replace($l, '"[^"]*"', '""')
            foreach ($n in $names) { if ($bare -cmatch "\b$([regex]::Escape($n))\b") { $fails.Add("Implementation name '$n' in $(Get-Rel $Root $f):$($i + 1)") } }
            $fm = [regex]::Match($bare, '\b[\w./-]+\.(xaml|cs)\b')
            if ($fm.Success) { $fails.Add("File name '$($fm.Value)' in $(Get-Rel $Root $f):$($i + 1)") }
        }
    }

    # 5. openspec validate --strict.
    Push-Location $OsBase
    try { $out = & openspec validate $Change --strict 2>&1 | Out-String; $code = $LASTEXITCODE } finally { Pop-Location }
    if ($code -ne 0) { $fails.Add("openspec validate $Change --strict failed:`n" + (($out.TrimEnd() -split "`r?`n" | ForEach-Object { "    $_" }) -join "`n")) }

    foreach ($n in $notSpecified) { Write-Host "Not specified: $n" }
    if ($fails.Count -gt 0) {
        foreach ($f in $fails) { Write-Host "FAIL $f" }
        Write-Host "Check failed: $($fails.Count) problems."
        exit 3
    }
    $reqTotal = ($models.Values | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum
    $scnTotal = ($models.Values | ForEach-Object { foreach ($k in $_.Keys) { $_[$k].Count } } | Measure-Object -Sum).Sum
    Write-Host "Check passed: $($caps.Count) capabilities, $reqTotal requirements, $scnTotal scenarios, $($items.Count) trace rows ($($notSpecified.Count) not specified)."
    exit 0
}

# ---------------------------------------------------------------------------------------------------------------
# Draft mode
# ---------------------------------------------------------------------------------------------------------------

$existingSpecs = @(Get-ChildItem -LiteralPath (Join-Path $OsBase 'openspec/specs') -Recurse -Filter spec.md -ErrorAction SilentlyContinue)
$blockers = @()
if (Test-Path -LiteralPath $ChangeDir) { $blockers += "$($OsPrefix)openspec/changes/$Change/" }
foreach ($p in $TracePath, $DraftDocPath, $AgentPath) { if (Test-Path -LiteralPath $p) { $blockers += (Get-Rel $Root $p) } }
if ($existingSpecs.Count -gt 0) { $blockers += "$($OsPrefix)openspec/specs/ already has $($existingSpecs.Count) specs" }
if ($blockers.Count -gt 0 -and -not $Force) {
    [Console]::Error.WriteLine('Refusing to overwrite (use -Force):')
    foreach ($b in $blockers) { [Console]::Error.WriteLine("  $b") }
    exit 1
}

if (-not (Test-Path -LiteralPath $ChangeDir)) {
    Push-Location $OsBase
    try { $out = & openspec new change $Change 2>&1 | Out-String; $code = $LASTEXITCODE } finally { Pop-Location }
    if ($code -ne 0 -or -not (Test-Path -LiteralPath $ChangeDir)) { Write-Fail "openspec new change $Change failed:`n$out" 2 }
}

# proposal.md and tasks.md: written once, kept on -Force (the agent adds open questions).
$proposalPath = Join-Path $ChangeDir 'proposal.md'
if (-not (Test-Path -LiteralPath $proposalPath)) {
    $capLines = ($caps | ForEach-Object { "- ``$($_.id)``: $($_.summary -replace '\s*\(candidate\)', '')" }) -join "`n"
    Write-Text $proposalPath @"
# Proposal

## Why

The app has no OpenSpec baseline. Every later change (characterization tests, coverage gates, the web migration)
is matched against specs that describe today's behavior. This change adds them, drafted from ``docs/system.md`` and
``docs/wpf-inventory.json`` and checked with ``$CheckCmd``.

## What Changes

- One spec per capability of the ``docs/system.md`` capability map, describing current behavior, known gaps included.
- No code changes. Gaps stay as they are; fixing one is its own change.

## Capabilities

### New Capabilities

$capLines

### Modified Capabilities

None.

## Impact

- ``openspec/specs/`` gets $($caps.Count) specs when this change is archived.
- ``docs/spec-trace.md`` maps every inventory item and gap to a requirement and scenario.

## Open questions

None yet. The spec drafter adds here what the code does not settle.
"@
}
$tasksPath = Join-Path $ChangeDir 'tasks.md'
if (-not (Test-Path -LiteralPath $tasksPath)) {
    $n = 0
    $capTasks = ($caps | ForEach-Object { $n++; "- [ ] 1.$n Draft ``$($_.id)`` and fill its trace rows.`n  Verify: ``$CheckCmd`` reports no FILL or trace problem for ``$($_.id)``." }) -join "`n"
    Write-Text $tasksPath @"
# Tasks

## 1. Draft the specs (the spec-drafting agent, docs/spec-drafting.md)

$capTasks

## 2. Check and review

- [ ] 2.1 Run the check until it passes.
  Verify: ``$CheckCmd`` exits 0.
- [ ] 2.2 A person reviews the specs, the open questions in proposal.md and the "not specified" rows of the trace.
  Verify: the merge request is approved.

## Workflow follow-up

- After merge: ``openspec archive $Change`` creates the main specs in ``openspec/specs/``.
"@
}

# Spec skeletons: re-created only while they still hold FILL.
foreach ($c in $caps) {
    $f = Join-Path $ChangeDir "specs/$($c.id)/spec.md"
    if ((Test-Path -LiteralPath $f) -and -not ((Read-Text $f) -match '\bFILL\b')) { continue }
    $mine = @($items | Where-Object { (Get-PreCapability $_) -eq $c.id } | ForEach-Object { "$($_.key) ($($_.evidence))" })
    $itemText = if ($mine.Count -gt 0) { $mine -join '; ' } else { 'none pre-assigned; see docs/spec-trace.md' }
    $notes = if (@($c.notes).Count -gt 0) { (@($c.notes) | ForEach-Object { $_.Replace('-->', '- ->') }) -join "`n" } else { '(no notes)' }
    Write-Text $f @"
## ADDED Requirements

<!-- FILL: write the requirements of $($c.id) as today's behavior (docs/spec-drafting.md). Trace items: $itemText -->

<!-- docs/system.md notes for $($c.id), for reference only:
$notes
-->

### Requirement: FILL first requirement of $($c.id)
The system SHALL FILL.

#### Scenario: FILL first scenario of $($c.id)
- **GIVEN** FILL
- **WHEN** FILL
- **THEN** FILL
"@
}

# Trace: answers are kept by item key on -Force.
$old = Read-Trace $TracePath
$rows = foreach ($it in $items) {
    $cap = Get-PreCapability $it; $req = 'FILL'; $scn = 'FILL'; $note = ''
    $cands = Get-CandidateCapabilities $it
    if ($cands.Count -gt 1) { $note = "candidates: $($cands -join ', ')" }
    if ($old.Contains($it.key)) {
        $o = $old[$it.key]
        if ($o.capability -and $o.capability -ne 'FILL') { $cap = $o.capability }
        if ($o.requirement -and $o.requirement -ne 'FILL') { $req = $o.requirement }
        if ($o.scenario -and $o.scenario -ne 'FILL') { $scn = $o.scenario }
        $note = $o.note
    }
    "| ``$($it.key)`` | $(Format-Cell $it.evidence) | $(Format-Cell $cap) | $(Format-Cell $req) | $(Format-Cell $scn) | $(Format-Cell $note) |"
}
Write-Text $TracePath @"
# Spec trace

Generated by ``New-WpfBaselineSpecs.ps1``. One row per inventory item and per open gap of ``docs/system.md``. The spec
drafter fills Capability (where it says FILL), the exact ``### Requirement:`` heading and the exact ``#### Scenario:``
heading that cover the item. ``n/a`` in Requirement needs a reason in Note. ``$CheckCmd`` checks every row.

| Item | Evidence | Capability | Requirement | Scenario | Note |
|---|---|---|---|---|---|
$($rows -join "`n")
"@

Write-Text $DraftDocPath $DraftDoc
Write-Text $AgentPath $AgentDoc

# A copy of this script, so the agent can run -Check from the repo.
$self = $PSCommandPath
if ([IO.Path]::GetFullPath($self) -ne [IO.Path]::GetFullPath($ScriptCopy)) { Write-Text $ScriptCopy (Read-Text $self) }

Write-Host "Change: $($OsPrefix)openspec/changes/$Change ($($caps.Count) capability skeletons)"
Write-Host "Trace: docs/spec-trace.md ($($items.Count) rows, $(@($items | Where-Object { (Get-PreCapability $_) -eq 'FILL' }).Count) without a capability)"
Write-Host 'Agent: docs/spec-drafting.md, .github/agents/spec-drafter.agent.md'
Write-Host "Next: let the agent follow docs/spec-drafting.md (or: copilot --agent spec-drafter), then run: $CheckCmd"
exit 0
