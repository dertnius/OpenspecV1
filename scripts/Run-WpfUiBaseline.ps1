<#
.SYNOPSIS
    Runs the WPF UI tests (FlaUI) and turns their evidence into report.html and testrun.pdf.

.DESCRIPTION
    1. Builds the WPF app and WPF/ExpenseItDemo.UiTests with -warnaserror.
    2. Runs the UI tests with a TRX logger. They start ExpenseIt9.exe for every scenario and take over the screen,
       mouse and keyboard: keep the desktop free, with no full-screen apps and Do Not Disturb on.
    3. Builds report.html in the evidence folder from the TRX outcomes, manifest.json (screenshots, video offsets)
       and the GIVEN/WHEN/THEN text of WPF/openspec/specs, in the order of scenario-coverage.md.
    4. Prints it to testrun.pdf with headless Microsoft Edge. If Edge fails, report.html is still there.

    The evidence folder is EVIDENCE_DIR (relative to the repo root), default WPF/evidence/baseline.
    The video (full-run.mp4) needs ffmpeg: -FfmpegPath, FFMPEG_PATH or PATH. It is git-ignored.

.EXAMPLE
    powershell -File scripts/Run-WpfUiBaseline.ps1 -FfmpegPath C:\tools\ffmpeg\bin\ffmpeg.exe

.EXAMPLE
    # One capability only; the other scenarios keep their earlier screenshots in the report.
    powershell -File scripts/Run-WpfUiBaseline.ps1 -Filter "FullyQualifiedName~ApplicationShell"

.EXAMPLE
    # Rebuild report.html and testrun.pdf from the last run without running the tests.
    powershell -File scripts/Run-WpfUiBaseline.ps1 -ReportOnly
#>
[CmdletBinding()]
param(
    [string] $EvidenceDir = $env:EVIDENCE_DIR,
    [string] $FfmpegPath  = $env:FFMPEG_PATH,
    [string] $Filter      = '',
    [switch] $ReportOnly,
    [int]    $Countdown   = 5
)

$ErrorActionPreference = 'Stop'

$repo     = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$wpf      = Join-Path $repo 'WPF'
$uiProj   = Join-Path $wpf 'ExpenseItDemo.UiTests'
$results  = Join-Path $uiProj 'TestResults'
$trxName  = 'ui-baseline.trx'
if ([string]::IsNullOrWhiteSpace($EvidenceDir)) { $EvidenceDir = 'WPF/evidence/baseline' }
if (-not [System.IO.Path]::IsPathRooted($EvidenceDir)) { $EvidenceDir = Join-Path $repo $EvidenceDir }
$EvidenceDir = [System.IO.Path]::GetFullPath($EvidenceDir)
New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null

function Get-Dotnet {
    $cmd = Get-Command dotnet -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $fallback = Join-Path $env:ProgramFiles 'dotnet\dotnet.exe'
    if (Test-Path $fallback) { return $fallback }
    throw 'dotnet not found on PATH or in Program Files.'
}

# ---------------------------------------------------------------- 1-2: build and run
if (-not $ReportOnly) {
    $dotnet = Get-Dotnet
    & $dotnet build (Join-Path $wpf 'ExpenseItDemo\ExpenseItDemo.csproj') -warnaserror --nologo -v q
    if ($LASTEXITCODE -ne 0) { throw 'Building the WPF app failed.' }
    & $dotnet build $uiProj -warnaserror --nologo -v q
    if ($LASTEXITCODE -ne 0) { throw 'Building the UI tests failed.' }

    Write-Warning 'The UI tests open ExpenseIt windows and use the mouse and keyboard. Hands off until the run ends.'
    for ($i = $Countdown; $i -gt 0; $i--) { Write-Host "Starting in $i s..."; Start-Sleep -Seconds 1 }

    $env:EVIDENCE_DIR = $EvidenceDir
    if (-not [string]::IsNullOrWhiteSpace($FfmpegPath)) { $env:FFMPEG_PATH = $FfmpegPath }
    $testArgs = @('test', $uiProj, '--no-build', '--logger', "trx;LogFileName=$trxName", '--results-directory', $results,
                  '--logger', 'console;verbosity=normal')
    if ($Filter) { $testArgs += @('--filter', $Filter) }
    & $dotnet @testArgs
    $testExit = $LASTEXITCODE
    Write-Host "dotnet test exited with $testExit; building the report anyway."
}

# ---------------------------------------------------------------- 3: report
$trxPath = Join-Path $results $trxName
$outcomes = @{}
if (Test-Path $trxPath) {
    [xml] $trx = Get-Content -Raw -Encoding UTF8 $trxPath
    foreach ($r in $trx.TestRun.Results.UnitTestResult) {
        $message = ''
        if ($r.Output -and $r.Output.ErrorInfo) { $message = [string] $r.Output.ErrorInfo.Message }
        $outcomes[$r.testName] = [pscustomobject]@{ Outcome = $r.outcome; Message = $message; RunAt = $trx.TestRun.Times.start }
    }
} else {
    Write-Warning "No TRX at ${trxPath}: outcomes are shown as unknown."
}

$manifestPath = Join-Path $EvidenceDir 'manifest.json'
$manifest = if (Test-Path $manifestPath) { Get-Content -Raw -Encoding UTF8 $manifestPath | ConvertFrom-Json } else { $null }
$videoRun = if ($manifest -and $manifest.Video) { $manifest.Video.RunId } else { $null }

# GIVEN/WHEN/THEN lines per "capability / Scenario", from the main specs.
$scenarioText = @{}
foreach ($spec in Get-ChildItem (Join-Path $wpf 'openspec\specs') -Recurse -Filter spec.md) {
    $cap = $spec.Directory.Name
    $current = $null
    foreach ($line in Get-Content -Encoding UTF8 $spec.FullName) {
        if ($line -match '^#### Scenario:\s*(.+?)\s*$') { $current = "$cap / $($Matches[1])"; $scenarioText[$current] = @(); continue }
        if ($line -match '^#') { $current = $null; continue }
        if ($current -and $line -match '^\s*-\s+\S') { $scenarioText[$current] += $line.Trim().Substring(2) }
    }
}

# Scenario order and status from the matrix.
$rows = @()
foreach ($line in Get-Content -Encoding UTF8 (Join-Path $wpf 'ExpenseItDemo.Tests\scenario-coverage.md')) {
    $cells = $line.Split('|') | ForEach-Object { $_.Trim() }
    if ($cells.Count -ge 6 -and $cells[1] -match '^[a-z0-9-]+$') {
        $rows += [pscustomobject]@{ Name = "$($cells[1]) / $($cells[2])"; Capability = $cells[1]; Scenario = $cells[2]; Status = $cells[3]; Reason = $cells[4] }
    }
}
$uiRows     = @($rows | Where-Object { $_.Status -match '\bui\b' })
$manualRows = @($rows | Where-Object { $_.Status -eq 'manual' })

function Enc([string] $s) { [System.Net.WebUtility]::HtmlEncode($s) }
function Format-SpecLine([string] $s) {
    $h = Enc $s
    $h = [regex]::Replace($h, '\*\*(.+?)\*\*', '<b>$1</b>')
    [regex]::Replace($h, '`(.+?)`', '<code>$1</code>')
}
function Format-Offset([double] $seconds) { [TimeSpan]::FromSeconds([math]::Floor($seconds)).ToString('hh\:mm\:ss') }

# UI tests that pin a known gap ([Trait("Gap", "true")]): their pass means "the app still behaves as pinned".
$gaps = @{}
foreach ($file in Get-ChildItem $uiProj -Filter *.cs -Recurse | Where-Object { $_.FullName -notmatch '\\(bin|obj|Harness)\\' }) {
    $text = Get-Content -Raw -Encoding UTF8 $file.FullName
    foreach ($m in [regex]::Matches($text, '\[(?:Xunit\.)?Fact\(DisplayName\s*=\s*"(?<name>[^"]+)"\)\](?<attrs>(?:\s*\[[^\]]*\])*)')) {
        if ($m.Groups['attrs'].Value -match 'Trait\(\s*"Gap"\s*,\s*"true"\s*\)') { $gaps[$m.Groups['name'].Value] = $true }
    }
}

# Header facts: commit, physical resolution, scaling.
$commit = (& git -C $repo rev-parse --short HEAD 2>$null)
$dirty  = if (& git -C $repo status --porcelain 2>$null) { ' (with uncommitted changes)' } else { '' }
Add-Type -AssemblyName System.Windows.Forms
$logical  = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$video    = Get-CimInstance Win32_VideoController | Where-Object CurrentHorizontalResolution | Select-Object -First 1
$physical = if ($video) { "$($video.CurrentHorizontalResolution) x $($video.CurrentVerticalResolution)" } else { 'unknown' }
$scale    = if ($video) { '{0:P0}' -f ($video.CurrentHorizontalResolution / $logical.Width) } else { 'unknown' }

$passed = @($uiRows | Where-Object { $outcomes[$_.Name] -and $outcomes[$_.Name].Outcome -eq 'Passed' }).Count
$failed = @($uiRows | Where-Object { $outcomes[$_.Name] -and $outcomes[$_.Name].Outcome -eq 'Failed' }).Count
$notRun = $uiRows.Count - $passed - $failed

$sb = New-Object System.Text.StringBuilder
[void] $sb.AppendLine(@"
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>ExpenseIt WPF baseline</title>
<style>
  body { font-family: 'Segoe UI', sans-serif; font-size: 11pt; color: #1b1b1b; margin: 24px; }
  h1 { margin-bottom: 4px; } h2 { margin-top: 28px; border-bottom: 2px solid #ccc; padding-bottom: 4px; }
  table.facts td { padding: 2px 12px 2px 0; vertical-align: top; }
  section.scenario { break-inside: avoid; page-break-inside: avoid; border: 1px solid #ddd; border-radius: 6px; padding: 10px 14px; margin: 14px 0; }
  section.scenario h3 { margin: 0 0 6px 0; font-size: 12pt; }
  .badge { display: inline-block; padding: 1px 8px; border-radius: 10px; font-size: 9pt; font-weight: 600; margin-left: 8px; }
  .Passed { background: #dff3e4; color: #0b6b2b; } .Failed { background: #fde2e1; color: #a4161a; } .Unknown { background: #eee; color: #555; }
  .Gap { background: #fff1cc; color: #7a5200; }
  ul.spec { margin: 4px 0 8px 18px; padding: 0; } ul.spec li { margin: 1px 0; }
  .meta { color: #555; font-size: 9pt; } .error { color: #a4161a; white-space: pre-wrap; font-size: 9pt; }
  figure { margin: 8px 0; } figure img { max-width: 100%; max-height: 520px; border: 1px solid #ccc; }
  figcaption { font-size: 9pt; color: #555; }
  code { font-family: Consolas, monospace; font-size: 10pt; background: #f4f4f4; padding: 0 3px; }
</style></head><body>
<h1>ExpenseIt WPF baseline</h1>
<table class="facts">
<tr><td>Generated</td><td>$(Get-Date -Format 'yyyy-MM-dd HH:mm')</td></tr>
<tr><td>Commit</td><td>$(Enc $commit)$dirty</td></tr>
<tr><td>Screen</td><td>$physical physical, scaling $scale</td></tr>
<tr><td>Scenarios</td><td>$($uiRows.Count) driven with FlaUI: $passed passed, $failed failed, $notRun not run in the last run; $(@($uiRows | Where-Object { $gaps[$_.Name] }).Count) pin a known gap</td></tr>
<tr><td>Video</td><td>$(if ($videoRun) { "full-run.mp4 (run $videoRun), attached to the PR; times below point into it" } else { 'none for the last run' })</td></tr>
</table>
"@)

$lastCap = ''
foreach ($row in $uiRows) {
    if ($row.Capability -ne $lastCap) { [void] $sb.AppendLine("<h2>$(Enc $row.Capability)</h2>"); $lastCap = $row.Capability }
    $o = $outcomes[$row.Name]
    $outcome = if ($o) { $o.Outcome } else { 'Unknown' }
    $label = if ($o) { $outcome } else { 'not run' }
    $entry = $null
    if ($manifest -and $manifest.Scenarios) { $entry = $manifest.Scenarios.PSObject.Properties[$row.Name].Value }

    $gapBadge = ''
    if ($gaps[$row.Name]) {
        $gapBadge = '<span class="badge Gap" title="The test pins behavior that differs from the spec, until a change settles it.">pinned gap</span>'
    }
    [void] $sb.AppendLine("<section class=""scenario""><h3>$(Enc $row.Scenario)<span class=""badge $outcome"">$label</span>$gapBadge</h3>")
    $lines = $scenarioText[$row.Name]
    if ($lines) { [void] $sb.AppendLine('<ul class="spec">' + (($lines | ForEach-Object { "<li>$(Format-SpecLine $_)</li>" }) -join '') + '</ul>') }
    if ($entry) {
        $meta = "Run $($entry.RunId)"
        if ($null -ne $entry.VideoOffsetSeconds -and $entry.RunId -eq $videoRun) { $meta += " &middot; video at <b>$(Format-Offset $entry.VideoOffsetSeconds)</b>" }
        [void] $sb.AppendLine("<div class=""meta"">$meta</div>")
    }
    if ($o -and $o.Message) { [void] $sb.AppendLine("<div class=""error"">$(Enc $o.Message)</div>") }
    if ($entry -and $entry.Screenshots) {
        foreach ($shot in $entry.Screenshots) {
            if (Test-Path (Join-Path $EvidenceDir $shot)) {
                $step = ($shot -replace '^.*--\d\d-', '' -replace '\.png$', '' -replace '-', ' ')
                [void] $sb.AppendLine("<figure><img src=""$(Enc $shot)"" alt=""$(Enc $step)""><figcaption>$(Enc $step)</figcaption></figure>")
            }
        }
    }
    [void] $sb.AppendLine('</section>')
}

if ($manualRows.Count -gt 0) {
    [void] $sb.AppendLine('<h2>Not in the baseline (walked by hand)</h2><ul>')
    foreach ($row in $manualRows) { [void] $sb.AppendLine("<li>$(Enc $row.Name): $(Enc $row.Reason)</li>") }
    [void] $sb.AppendLine('</ul>')
}
[void] $sb.AppendLine('</body></html>')

$html = Join-Path $EvidenceDir 'report.html'
[System.IO.File]::WriteAllText($html, $sb.ToString(), (New-Object System.Text.UTF8Encoding $false))
Write-Host "Report: $html"

# ---------------------------------------------------------------- 4: PDF
$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
$pdf = Join-Path $EvidenceDir 'testrun.pdf'
if (-not $edge) {
    Write-Warning 'Microsoft Edge not found: print report.html to PDF by hand.'
} else {
    if (Test-Path $pdf) { Remove-Item $pdf }
    $uri = ([System.Uri] $html).AbsoluteUri
    # A separate profile folder keeps the headless Edge away from the user's running browser.
    $profileDir = Join-Path $env:TEMP 'wpf-ui-baseline-edge'
    $edgeArgs = @('--headless', '--disable-gpu', '--no-pdf-header-footer', "--user-data-dir=`"$profileDir`"",
                  "--print-to-pdf=`"$pdf`"", $uri)
    $p = Start-Process -FilePath $edge -ArgumentList $edgeArgs -Wait -PassThru -WindowStyle Hidden
    if (Test-Path $pdf) { Write-Host "PDF: $pdf" } else { Write-Warning "Edge exited with $($p.ExitCode) and wrote no PDF: print report.html by hand." }
}

if (-not $ReportOnly -and $testExit -ne 0) { exit $testExit }
