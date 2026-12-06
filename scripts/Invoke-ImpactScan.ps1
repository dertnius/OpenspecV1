<#
.SYNOPSIS
    Impact scan for a database-only change: who depends on a table?

.DESCRIPTION
    Runs db/verify/impact.sql for each table (database side), searches application
    repos for the table name (code side), and writes one Markdown report to paste
    into /openspec-propose or proposal.md.  Read-only: changes nothing.

.EXAMPLE
    .\scripts\Invoke-ImpactScan.ps1 -Server localhost -Database AdventureWorks_Scratch `
        -Table Sales.SalesOrderHeader -RepoPath C:\src\shop-api, C:\src\reports

.EXAMPLE
    # SQL login instead of Windows auth
    .\scripts\Invoke-ImpactScan.ps1 -Server sql01 -Database AdventureWorks_Scratch `
        -Table Sales.SalesOrderHeader -AuthArgs '-U','svc_scan','-P',$env:SQL_PWD
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]   $Server,
    [Parameter(Mandatory)] [string]   $Database,
    [Parameter(Mandatory)] [string[]] $Table,            # schema.table, e.g. Sales.SalesOrderHeader
    [string[]] $RepoPath = @(),                          # application repos to search
    [string[]] $AuthArgs = @('-E'),                      # sqlcmd auth flags; default Windows auth
    [string]   $SqlFile  = (Join-Path $PSScriptRoot '..\db\verify\impact.sql'),
    [string]   $OutDir   = (Join-Path $PSScriptRoot '..\snapshots'),
    [string[]] $Include  = @('*.cs','*.sql','*.py','*.ps1','*.java','*.ts','*.js','*.dtsx','*.rdl','*.json','*.config','*.yml','*.yaml')
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) { throw 'sqlcmd not found on PATH.' }
if (-not (Test-Path $SqlFile)) { throw "SQL file not found: $SqlFile" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

foreach ($t in $Table) {
    # The name goes into SQL via a sqlcmd variable: allow only schema.table made of word characters.
    if ($t -notmatch '^\[?\w+\]?\.\[?\w+\]?$') { throw "Table must look like schema.table, got '$t'." }
    $bare = ($t -split '\.')[-1].Trim('[', ']')

    $report = New-Object System.Collections.Generic.List[string]
    $report.Add("# Impact scan: $t")
    $report.Add('')
    $report.Add("Server ``$Server``, database ``$Database``, $(Get-Date -Format 'yyyy-MM-dd HH:mm').")
    $report.Add('')
    $report.Add('## Inside the database')
    $report.Add('')
    $report.Add('```')

    # -b: fail on SQL error, -W: trim spaces, -s: column separator
    $dbOut = & sqlcmd -S $Server -d $Database @AuthArgs -b -W -s ' | ' -v "Table=$t" -i $SqlFile 2>&1
    $code = $LASTEXITCODE
    foreach ($line in $dbOut) { $report.Add([string]$line) }
    $report.Add('```')
    if ($code -ne 0) { Write-Warning "sqlcmd exited with $code for $t; see the report." }

    $report.Add('')
    $report.Add('## Outside the database (application repos)')
    $report.Add('')
    if ($RepoPath.Count -eq 0) {
        $report.Add('Not searched: pass -RepoPath with the repos that query this database.')
    }
    foreach ($repo in $RepoPath) {
        if (-not (Test-Path $repo)) { $report.Add("- ``$repo``: path not found"); continue }
        $hits = Get-ChildItem -Path $repo -Recurse -File -Include $Include -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '[\\/](\.git|bin|obj|node_modules)[\\/]' } |
            Select-String -Pattern $bare -SimpleMatch
        $report.Add("### $repo ($(@($hits).Count) hits)")
        $report.Add('')
        foreach ($h in $hits) {
            $rel = $h.Path.Substring($repo.TrimEnd('\','/').Length).TrimStart('\','/')
            $report.Add("- ``$($rel):$($h.LineNumber)`` $($h.Line.Trim())")
        }
        $report.Add('')
    }

    $report.Add('## Review')
    $report.Add('')
    $report.Add('Mark every item above as OK or must check, and copy the list into proposal.md under Impact.')
    $report.Add('Not covered: dynamic SQL, other databases, reports and SSIS packages outside the repos given.')

    $file = Join-Path $OutDir ("impact-{0}.md" -f ($t -replace '[\[\]]', ''))
    $report | Set-Content -Path $file -Encoding UTF8
    Write-Host "Wrote $file"
}
