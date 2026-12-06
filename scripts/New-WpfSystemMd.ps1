<#
.SYNOPSIS
    Writes a system.md skeleton, a facts inventory and fill instructions for a WPF repo.

.DESCRIPTION
    Scans the repo at -Path (read-only; XAML is parsed as XML, C# is matched with regular expressions; dotnet is
    never run) and writes to -OutDir:

      docs/wpf-inventory.json   the facts, each with file:line evidence: projects, startup window, views, which view
                                opens which (modal or not), commands and key gestures, menus, access keys, validation
                                rules, data providers and inline seed data, model classes, persistence calls, gap hints
      docs/system.md            a skeleton: facts filled in, behavior left as <!-- FILL: ... --> holes
      docs/system-md-fill.md    instructions for the agent that fills the holes ("follow docs/system-md-fill.md")
      evals/system-md/eval.yaml with -Eval: vally stimuli whose expected answers come from the inventory

    The output is UTF-8 without BOM, with LF line endings, without timestamps or absolute paths, so the same repo
    gives the same bytes on Windows and Linux.

    Exit codes: 0 written; 1 refused to overwrite (use -Force); 2 bad input (path missing, no WPF project).

.PARAMETER Path
    Root of the WPF repo to scan.

.PARAMETER OutDir
    Where to write the files. Default: -Path.

.PARAMETER Eval
    Also write evals/system-md/eval.yaml.

.PARAMETER Force
    Overwrite the output files if they exist.

.EXAMPLE
    pwsh ./scripts/New-WpfSystemMd.ps1 -Path ~/src/orders-wpf -Eval

.EXAMPLE
    pwsh ./scripts/New-WpfSystemMd.ps1 -Path C:\src\orders-wpf -OutDir C:\temp\preview
#>

#Requires -Version 7.2

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Path,
    [string] $OutDir,
    [switch] $Eval,
    [switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Xml.Linq

# ---------------------------------------------------------------------------------------------------------------
# Helpers. The file walk, ordinal sort and path helpers are copied from New-WpfMigrationAgentsMd.ps1, so that each
# script stays one file to copy into a repo. Keep them in step.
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

# Sorts objects by .file (ordinal), then .line, then an optional extra key.
function Sort-ByFileLine($Items, [string] $Extra) {
    $list = @($Items | Where-Object { $null -ne $_ })
    if ($list.Count -lt 2) { return , $list }
    $keys = [string[]]@(foreach ($i in $list) {
            $x = if ($Extra) { [string]$i.$Extra } else { '' }
            '{0}|{1:D8}|{2}' -f $i.file, [int]$i.line, $x
        })
    $arr = [object[]]$list
    [Array]::Sort($keys, $arr, [StringComparer]::Ordinal)
    return , $arr
}

function Get-LineAt([string] $Text, [int] $Index) {
    $n = 1
    for ($i = 0; $i -lt $Index; $i++) { if ($Text[$i] -eq "`n") { $n++ } }
    return $n
}

function Get-Attr($El, [string] $Name) {
    $a = $El.Attribute([System.Xml.Linq.XName]::Get($Name))
    if ($a) { return $a.Value } else { return $null }
}

$XamlNs = 'http://schemas.microsoft.com/winfx/2006/xaml'
function Get-XAttr($El, [string] $Name) {
    $a = $El.Attribute([System.Xml.Linq.XName]::Get($Name, $XamlNs))
    if ($a) { return $a.Value } else { return $null }
}

function Get-XLine($Node) { return ([System.Xml.IXmlLineInfo]$Node).LineNumber }

function ConvertTo-Kebab([string] $Name) {
    $s = [regex]::Replace($Name, '([a-z0-9])([A-Z])', '$1-$2')
    $s = [regex]::Replace($s, '([A-Z]+)([A-Z][a-z])', '$1-$2')
    $s = ($s.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
    return $s
}

function ConvertTo-Ascii([string] $Text) { return ($Text -replace '[^\x20-\x7E]', '?') }

function Get-CleanText([string] $Text) {
    if ($null -eq $Text) { return '' }
    return (($Text -replace '\s+', ' ').Trim())
}

# Access key of a label text: the character after the first single underscore ("__" is a literal underscore).
function Get-AccessKey([string] $Text) {
    if (-not $Text) { return $null }
    $t = $Text.Replace('__', "`0")
    $m = [regex]::Match($t, '_([A-Za-z0-9])')
    if ($m.Success) { return $m.Groups[1].Value.ToUpperInvariant() }
    return $null
}

function Remove-AccessMarker([string] $Text) {
    if (-not $Text) { return $Text }
    $t = $Text.Replace('__', "`0")
    $t = [regex]::Replace($t, '_([A-Za-z0-9])', '$1', 'None', [TimeSpan]::FromSeconds(1))
    return (Get-CleanText $t.Replace("`0", '_'))
}

function Format-Gesture([string] $Key, [string[]] $Modifiers) {
    $order = @('Control', 'Alt', 'Shift', 'Windows')
    $names = @{ Control = 'Ctrl'; Alt = 'Alt'; Shift = 'Shift'; Windows = 'Win' }
    $parts = foreach ($o in $order) { if ($Modifiers -contains $o) { $names[$o] } }
    $k = $Key -replace '^D([0-9])$', '$1'
    return ((@($parts) + $k) -join '+')
}

# ---------------------------------------------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    Write-Fail "Path not found or not a folder: $Path" 2
}
$Root = (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\', '/')
if (-not $OutDir) { $OutDir = $Root }
$RepoName = [IO.Path]::GetFileName($Root)

$files = @(Get-RepoFiles $Root)
$rel = @{}
foreach ($f in $files) { $rel[$f] = Get-Rel $Root $f }
$text = @{}
function Get-Text([string] $File) {
    # CRLF and lone CR both become LF, as the XML parser counts them, so line numbers agree everywhere.
    if (-not $text.ContainsKey($File)) { $text[$File] = ([IO.File]::ReadAllText($File) -replace "`r`n?", "`n") }
    return $text[$File]
}

# ---------------------------------------------------------------------------------------------------------------
# Projects
# ---------------------------------------------------------------------------------------------------------------

$projects = [System.Collections.Generic.List[object]]::new()
foreach ($proj in ($files | Where-Object { $_ -like '*.csproj' })) {
    $xml = Get-Text $proj
    $name = [IO.Path]::GetFileNameWithoutExtension($proj)
    $get = { param($tag, $default) if ($xml -match "<$tag>\s*([^<]+?)\s*</$tag>") { $Matches[1] } else { $default } }
    $fw = $null
    if ($xml -match 'Include="xunit') { $fw = 'xUnit' }
    elseif ($xml -match 'Include="NUnit"') { $fw = 'NUnit' }
    elseif ($xml -match 'Include="MSTest') { $fw = 'MSTest' }
    $refs = foreach ($m in [regex]::Matches($xml, '<ProjectReference\s+Include="([^"]+)"')) {
        $p = $m.Groups[1].Value.Replace('\', '/')
        [IO.Path]::GetFullPath([IO.Path]::Combine([IO.Path]::GetDirectoryName($proj), $p))
    }
    $projects.Add([pscustomobject]@{
            name          = $name
            file          = $rel[$proj]
            line          = 1
            outputType    = & $get 'OutputType' 'Library'
            assemblyName  = & $get 'AssemblyName' $name
            rootNamespace = & $get 'RootNamespace' $name
            targetFramework = & $get 'TargetFrameworks?' (& $get 'TargetFrameworkVersion' '<tfm>')
            # SDK style: <UseWPF>. Legacy .NET Framework: the WPF project type GUID or a PresentationFramework reference.
            useWpf        = [bool]($xml -match '(?i)<UseWPF>\s*true\s*</UseWPF>|60dc8134-eba5-43b8-bcc9-bb4bc16c2548|<Reference\s+Include="PresentationFramework\b')
            testFramework = $fw
            references    = @()
            _full         = $proj
            _dir          = [IO.Path]::GetDirectoryName($proj) + [IO.Path]::DirectorySeparatorChar
            _refs         = @($refs)
        })
}
foreach ($p in $projects) {
    $p.references = Get-OrdinalSorted @(foreach ($r in $p._refs) {
                $hit = $projects | Where-Object { $_._full -eq $r } | Select-Object -First 1
                if ($hit) { $hit.name } else { [IO.Path]::GetFileNameWithoutExtension($r) }
            })
}
$projects = Sort-ByFileLine $projects
$apps = @($projects | Where-Object { $_.useWpf -and -not $_.testFramework })
if ($apps.Count -eq 0) {
    Write-Fail "No WPF project found under $Root (no *.csproj outside test projects with <UseWPF>true</UseWPF>, the WPF project type GUID, or a PresentationFramework reference)." 2
}
$testDirs = @($projects | Where-Object { $_.testFramework } | ForEach-Object { $_._dir })

# Source files: every .cs and .xaml outside test projects.
$src = @($files | Where-Object {
        ($_ -like '*.cs' -or $_ -like '*.xaml') -and -not ($_ -like '*.g.cs' -or $_ -like '*.g.i.cs' -or $_ -match '[\\/]Properties[\\/][^\\/]+\.Designer\.cs$')
    } | Where-Object { $f = $_; -not ($testDirs | Where-Object { $f.StartsWith($_) }) })
$csFiles = @($src | Where-Object { $_ -like '*.cs' })
$xamlFiles = @($src | Where-Object { $_ -like '*.xaml' })

# ---------------------------------------------------------------------------------------------------------------
# XAML
# ---------------------------------------------------------------------------------------------------------------

$docs = [ordered]@{}
$parseErrors = [System.Collections.Generic.List[object]]::new()
foreach ($f in $xamlFiles) {
    try {
        $docs[$f] = [System.Xml.Linq.XDocument]::Parse((Get-Text $f), [System.Xml.Linq.LoadOptions]::SetLineInfo)
    }
    catch {
        $ex = $_.Exception
        while ($ex.InnerException) { $ex = $ex.InnerException }
        $msg = ($ex.Message -split "`n")[0].Trim()
        $parseErrors.Add([pscustomobject]@{ file = $rel[$f]; line = 1; message = $msg })
    }
}

$TemplateNames = @('ControlTemplate', 'DataTemplate', 'HierarchicalDataTemplate', 'ItemsPanelTemplate', 'Style')
function Test-InTemplate($El) {
    foreach ($a in $El.Ancestors()) { if ($TemplateNames -contains $a.Name.LocalName) { return $true } }
    return $false
}

$viewRoots = @('Window', 'UserControl', 'Page', 'NavigationWindow')
$views = [System.Collections.Generic.List[object]]::new()
$viewByName = @{}
$appXaml = $null
foreach ($f in $docs.Keys) {
    $root = $docs[$f].Root
    $local = $root.Name.LocalName
    if ($local -eq 'Application') { $appXaml = $f; continue }
    if ($viewRoots -notcontains $local) { continue }
    $cls = Get-XAttr $root 'Class'
    $name = if ($cls) { ($cls -split '\.')[-1] } else { [IO.Path]::GetFileNameWithoutExtension($f) }
    $v = [pscustomobject]@{
        name = $name; file = $rel[$f]; line = 1; kind = $local; class = $cls
        title = Get-Attr $root 'Title'
        width = Get-Attr $root 'Width'; height = Get-Attr $root 'Height'
        minWidth = Get-Attr $root 'MinWidth'; minHeight = Get-Attr $root 'MinHeight'
        sizeToContent = Get-Attr $root 'SizeToContent'
        startupLocation = Get-Attr $root 'WindowStartupLocation'
        dataContext = Get-Attr $root 'DataContext'
        defaultButton = $null; cancelButton = $null
        eventHandlers = @(); automationNames = 0; toolTips = 0; systemColors = 0
        _full = $f
    }
    $views.Add($v)
    $viewByName[$name] = $v
}
$views = Sort-ByFileLine $views
$viewNames = @($views | ForEach-Object { $_.name })
$viewByFile = @{}
foreach ($v in $views) { $viewByFile[$v._full] = $v }

# Owning class name of a .cs file (first partial/class declaration).
function Get-ClassOf([string] $File) {
    $m = [regex]::Match((Get-Text $File), '\bclass\s+(\w+)')
    if ($m.Success) { return $m.Groups[1].Value }
    return [IO.Path]::GetFileNameWithoutExtension($File)
}

# ---------------------------------------------------------------------------------------------------------------
# Commands and key gestures
# ---------------------------------------------------------------------------------------------------------------

$commands = [System.Collections.Generic.List[object]]::new()
$cmdByMember = @{}
function Add-Command($Cmd) {
    if ($cmdByMember.ContainsKey($Cmd.member)) { return $cmdByMember[$Cmd.member] }
    $commands.Add($Cmd); $cmdByMember[$Cmd.member] = $Cmd
    return $Cmd
}
function New-Command($Member, $Name, $Text, $Kind, $File, $Line) {
    [pscustomobject]@{ name = $Name; member = $Member; text = $Text; kind = $Kind; file = $File; line = $Line
        gestures = @(); usedIn = @() }
}
function Get-GesturesIn([string] $Snippet) {
    foreach ($g in [regex]::Matches($Snippet, 'new\s+KeyGesture\s*\(\s*Key\.(\w+)\s*(?:,\s*([^)]*))?\)')) {
        $mods = @([regex]::Matches($g.Groups[2].Value, 'ModifierKeys\.(\w+)') | ForEach-Object { $_.Groups[1].Value })
        Format-Gesture $g.Groups[1].Value $mods
    }
}

foreach ($f in $csFiles) {
    $t = Get-Text $f
    foreach ($m in [regex]::Matches($t, '(\w+)\s*=\s*new\s+RoutedUICommand\s*\(\s*"((?:[^"\\]|\\.)*)"\s*,\s*"([^"]*)"')) {
        $end = $t.IndexOf(';', $m.Index); if ($end -lt 0) { $end = $t.Length }
        $c = Add-Command (New-Command $m.Groups[1].Value $m.Groups[3].Value $m.Groups[2].Value 'routed' $rel[$f] (Get-LineAt $t $m.Index))
        $c.gestures = @($c.gestures) + @(Get-GesturesIn $t.Substring($m.Index, $end - $m.Index))
    }
    foreach ($m in [regex]::Matches($t, '(\w+)\s*=\s*new\s+RoutedCommand\s*\(\s*"([^"]*)"')) {
        [void](Add-Command (New-Command $m.Groups[1].Value $m.Groups[2].Value $null 'routed' $rel[$f] (Get-LineAt $t $m.Index)))
    }
    $pat = '(?:public|internal)\s+(?:static\s+)?(?:readonly\s+)?(?:ICommand|I?(?:Relay|Delegate|AsyncRelay|AsyncDelegate|Reactive)Command(?:<[^>]+>)?)\s+(\w+)\s*(?:\{|=>|=|;)'
    foreach ($m in [regex]::Matches($t, $pat)) {
        $n = $m.Groups[1].Value
        [void](Add-Command (New-Command $n ($n -replace 'Command$', '') $null 'binding' $rel[$f] (Get-LineAt $t $m.Index)))
    }
    $pat = '\[RelayCommand[^\]]*\]\s*(?:\[[^\]]*\]\s*)*(?:(?:public|private|internal|protected)\s+)?(?:async\s+)?[\w<>?]+\s+(\w+)\s*\('
    foreach ($m in [regex]::Matches($t, $pat)) {
        $n = ($m.Groups[1].Value -replace 'Async$', '') + 'Command'
        [void](Add-Command (New-Command $n ($n -replace 'Command$', '') $null 'binding (generated)' $rel[$f] (Get-LineAt $t $m.Index)))
    }
}
foreach ($f in $csFiles) {
    $t = Get-Text $f
    foreach ($m in [regex]::Matches($t, '(\w+)\.InputGestures\.Add\s*\(([^;]*)\)\s*;')) {
        if ($cmdByMember.ContainsKey($m.Groups[1].Value)) {
            $c = $cmdByMember[$m.Groups[1].Value]
            $c.gestures = @($c.gestures) + @(Get-GesturesIn $m.Groups[2].Value)
        }
    }
}

$Builtin = '^(ApplicationCommands|NavigationCommands|EditingCommands|MediaCommands|ComponentCommands|SystemCommands)\.(\w+)$'
function Resolve-CommandRef([string] $Value) {
    if (-not $Value) { return $null }
    $v = $Value.Trim()
    $b = [regex]::Match($v, '^\{Binding\s+(?:Path=)?([\w.]+)')
    if ($b.Success) { return [pscustomobject]@{ member = ($b.Groups[1].Value -split '\.')[-1]; kind = 'binding'; builtin = $null } }
    if ($v.StartsWith('{')) {
        $s = [regex]::Match($v, '^\{x:Static\s+(?:\w+:)?([\w.]+)\}')
        if (-not $s.Success) { return $null }
        $v = $s.Groups[1].Value
    }
    $v = ($v -split ':')[-1]
    $bm = [regex]::Match($v, $Builtin)
    if ($bm.Success) { return [pscustomobject]@{ member = $v; kind = 'builtin'; builtin = $v } }
    return [pscustomobject]@{ member = ($v -split '\.')[-1]; kind = 'routed'; builtin = $null }
}

function Get-CommandFor($Ref, [string] $File, [int] $Line) {
    if (-not $Ref) { return $null }
    if ($cmdByMember.ContainsKey($Ref.member)) { return $cmdByMember[$Ref.member] }
    if ($Ref.kind -eq 'builtin') {
        $name = ($Ref.member -split '\.')[-1]
        return (Add-Command (New-Command $Ref.member $name $null 'builtin' $File $Line))
    }
    return $null
}

$xamlGestures = [System.Collections.Generic.List[object]]::new()
foreach ($f in $docs.Keys) {
    foreach ($el in $docs[$f].Root.DescendantsAndSelf()) {
        $cmdAttr = Get-Attr $el 'Command'
        if ($cmdAttr) {
            $line = Get-XLine $el
            $c = Get-CommandFor (Resolve-CommandRef $cmdAttr) $rel[$f] $line
            if ($c) { $c.usedIn = @($c.usedIn) + "$($rel[$f]):$line" }
        }
        if ($el.Name.LocalName -in 'KeyBinding', 'MouseBinding') {
            $g = Get-Attr $el 'Gesture'
            if (-not $g) {
                $k = Get-Attr $el 'Key'
                if ($k) { $g = Format-Gesture $k @(((Get-Attr $el 'Modifiers') -split '[+,\s]+') | ForEach-Object { if ($_ -eq 'Ctrl') { 'Control' } else { $_ } }) }
            }
            $c = Get-CommandFor (Resolve-CommandRef (Get-Attr $el 'Command')) $rel[$f] (Get-XLine $el)
            if ($c -and $g) { $c.gestures = @($c.gestures) + $g }
            $xamlGestures.Add([pscustomobject]@{ file = $rel[$f]; line = Get-XLine $el; gesture = $g; command = if ($c) { $c.name } else { Get-Attr $el 'Command' } })
        }
    }
}
foreach ($c in $commands) {
    $c.gestures = Get-OrdinalSorted @($c.gestures)
    $c.usedIn = Get-OrdinalSorted @($c.usedIn)
}
$commands = Sort-ByFileLine $commands 'member'

# ---------------------------------------------------------------------------------------------------------------
# Views: menus, access keys, handlers, counts
# ---------------------------------------------------------------------------------------------------------------

$Bearing = @('Label', 'Button', 'MenuItem', 'RadioButton', 'CheckBox', 'AccessText', 'GroupBox', 'TabItem', 'Expander', 'ToggleButton', 'RepeatButton')
$Events = @('Click', 'Checked', 'Unchecked', 'Loaded', 'Unloaded', 'Closing', 'Closed', 'KeyDown', 'KeyUp', 'PreviewKeyDown',
    'GotFocus', 'LostFocus', 'GotKeyboardFocus', 'SelectionChanged', 'TextChanged', 'MouseDoubleClick', 'MouseDown',
    'MouseUp', 'MouseLeftButtonDown', 'Executed', 'CanExecute', 'ValueChanged', 'DropDownClosed', 'Initialized',
    'ContentRendered', 'Activated', 'Deactivated', 'Drop', 'SizeChanged', 'StateChanged', 'LocationChanged')
# Also any routed input event (Preview*, Mouse*, Touch*, Key*, Stylus*, Drag*) and any *Changed event.
$EventPattern = '^(Preview\w+|(Mouse|Touch|Key|Stylus|Drag|Manipulation)\w+|\w+Changed|\w+Opened|\w+Closed)$'

function Get-InnerText($El) {
    $parts = foreach ($n in $El.Nodes()) {
        if ($n -is [System.Xml.Linq.XText]) { $n.Value }
        elseif ($n -is [System.Xml.Linq.XElement]) {
            $ln = $n.Name.LocalName
            if ($ln.Contains('.') -or $Bearing -contains $ln -or $ln -eq 'Image') { continue }
            $tt = Get-Attr $n 'Text'
            if ($tt) { $tt } else { Get-InnerText $n }
        }
    }
    return (Get-CleanText (@($parts) -join ' '))
}

function Get-LabelText($El) {
    foreach ($a in 'Content', 'Header', 'Text') {
        $v = Get-Attr $El $a
        if ($v -and -not $v.StartsWith('{')) { return (Get-CleanText $v) }
    }
    if ($El.Name.LocalName -eq 'MenuItem') {
        $c = Get-CommandFor (Resolve-CommandRef (Get-Attr $El 'Command')) $null 0
        if ($c -and $c.text) { return $c.text }
        return ''
    }
    return (Get-InnerText $El)
}

$menus = [System.Collections.Generic.List[object]]::new()
$accessKeys = [System.Collections.Generic.List[object]]::new()
foreach ($v in $views) {
    $doc = $docs[$v._full]
    $handlers = [System.Collections.Generic.List[string]]::new()
    foreach ($el in $doc.Root.DescendantsAndSelf()) {
        $ln = $el.Name.LocalName
        foreach ($a in $el.Attributes()) {
            $an = $a.Name.LocalName
            if ($a.Name.NamespaceName -eq '' -and ($Events -contains $an -or $an -match $EventPattern)) {
                # A code-behind handler name, or an event bound to a view-model method ("{Event:Binding OnClosing}").
                if ($a.Value -match '^[A-Za-z_]\w*$') { $handlers.Add("$an=$($a.Value) (line $(Get-XLine $el))") }
                elseif ($a.Value -match '^\{[\w:]*Binding\s+(?:Path=)?(\w+)') { $handlers.Add("$an=binding $($Matches[1]) (line $(Get-XLine $el))") }
            }
            if ($an -eq 'AutomationProperties.Name') { $v.automationNames++ }
            if ($an -eq 'ToolTip') { $v.toolTips++ }
        }
        if ($ln.EndsWith('.ToolTip')) { $v.toolTips++ }
        if (Test-InTemplate $el) { continue }
        if ($ln -eq 'Button') {
            $label = Remove-AccessMarker (Get-LabelText $el)
            if ((Get-Attr $el 'IsDefault') -eq 'True') { $v.defaultButton = $label }
            if ((Get-Attr $el 'IsCancel') -eq 'True') { $v.cancelButton = $label }
        }
        if ($Bearing -notcontains $ln) { continue }
        $raw = Get-LabelText $el
        $scope = 'window'
        $parent = $el.Parent
        if ($ln -eq 'MenuItem') {
            $chain = @($el.Ancestors() | Where-Object { $_.Name.LocalName -eq 'MenuItem' })
            if ($el.Ancestors() | Where-Object { $_.Name.LocalName -eq 'ContextMenu' } | Select-Object -First 1) { $scope = 'context menu' }
            if ($chain.Count -gt 0) {
                [array]::Reverse($chain)
                $scope = 'menu: ' + ((@($chain | ForEach-Object { Remove-AccessMarker (Get-LabelText $_) })) -join ' > ')
            }
            $hasChildren = [bool]($el.Elements() | Where-Object { $_.Name.LocalName -eq 'MenuItem' } | Select-Object -First 1)
            if (-not $hasChildren) {
                $menuPath = @($chain | ForEach-Object { Remove-AccessMarker (Get-LabelText $_) }) + (Remove-AccessMarker $raw)
                $c = Get-CommandFor (Resolve-CommandRef (Get-Attr $el 'Command')) $rel[$v._full] (Get-XLine $el)
                $gesture = Get-Attr $el 'InputGestureText'
                if (-not $gesture -and $c -and @($c.gestures).Count -gt 0) { $gesture = $c.gestures[0] }
                $menus.Add([pscustomobject]@{
                        view = $v.name; file = $rel[$v._full]; line = Get-XLine $el
                        path = ($menuPath -join ' > '); command = if ($c) { $c.name } else { $null }
                        click = Get-Attr $el 'Click'; gesture = $gesture
                    })
            }
        }
        $key = Get-AccessKey $raw
        if ($key) {
            $accessKeys.Add([pscustomobject]@{
                    view = $v.name; file = $rel[$v._full]; line = Get-XLine $el; scope = $scope
                    key = $key; element = $ln; label = Remove-AccessMarker $raw; duplicate = $false
                })
        }
    }
    $v.eventHandlers = @($handlers)
    $v.systemColors = [regex]::Matches((Get-Text $v._full), 'SystemColors\.').Count
}
$groups = $accessKeys | Group-Object -Property { "$($_.view)|$($_.scope)|$($_.key)" }
foreach ($g in $groups) { if ($g.Count -gt 1) { foreach ($k in $g.Group) { $k.duplicate = $true } } }
$menus = Sort-ByFileLine $menus
$accessKeys = Sort-ByFileLine $accessKeys

# ---------------------------------------------------------------------------------------------------------------
# Startup and navigation
# ---------------------------------------------------------------------------------------------------------------

$startup = $null
if ($appXaml) {
    $su = Get-Attr $docs[$appXaml].Root 'StartupUri'
    if ($su) {
        $name = [IO.Path]::GetFileNameWithoutExtension($su)
        $hit = $views | Where-Object { [IO.Path]::GetFileNameWithoutExtension($_.file) -eq $name } | Select-Object -First 1
        if ($hit) { $name = $hit.name }
        $startup = [pscustomobject]@{ view = $name; how = 'StartupUri'; file = $rel[$appXaml]; line = Get-XLine $docs[$appXaml].Root.Attribute([System.Xml.Linq.XName]::Get('StartupUri')) }
    }
}
if (-not $startup) {
    # The Application class: x:Class of App.xaml (its code-behind often omits the base class), or ": Application".
    $appClasses = @(foreach ($f in $docs.Keys) {
            if ($docs[$f].Root.Name.LocalName -eq 'Application') { $c = Get-XAttr $docs[$f].Root 'Class'; if ($c) { ($c -split '\.')[-1] } }
        })
    foreach ($f in $csFiles) {
        $t = Get-Text $f
        if ($t -notmatch ':\s*(System\.Windows\.)?Application\b' -and $appClasses -notcontains (Get-ClassOf $f)) { continue }
        foreach ($m in [regex]::Matches($t, '(?:new\s+(\w+)\s*[({]|Get(?:Required)?Service<(\w+)>)')) {
            $n = if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }
            if ($viewNames -contains $n) {
                $startup = [pscustomobject]@{ view = $n; how = 'code'; file = $rel[$f]; line = Get-LineAt $t $m.Index }
                break
            }
        }
        if ($startup) { break }
    }
}

$navigation = [System.Collections.Generic.List[object]]::new()
foreach ($f in $csFiles) {
    $t = Get-Text $f
    $from = Get-ClassOf $f
    foreach ($m in [regex]::Matches($t, '(?:var|[\w.<>]+)\s+(\w+)\s*=\s*new\s+(\w+)\s*(\([^;{]*\))?\s*(\{[^;]*?\})?\s*;')) {
        $var = $m.Groups[1].Value; $type = $m.Groups[2].Value
        if ($viewNames -notcontains $type) { continue }
        $mode = $null
        if ($t -match "\b$var\.ShowDialog\s*\(") { $mode = 'modal' }
        elseif ($t -match "\b$var\.Show\s*\(") { $mode = 'modeless' }
        if (-not $mode) { continue }
        $owner = ($m.Groups[4].Value -match '\bOwner\s*=') -or ($t -match "\b$var\.Owner\s*=")
        $navigation.Add([pscustomobject]@{ from = $from; to = $type; mode = $mode; owner = [bool]$owner; file = $rel[$f]; line = Get-LineAt $t $m.Index })
    }
    foreach ($m in [regex]::Matches($t, 'new\s+(\w+)\s*(\(\s*\))?\s*(\{[^;]*?\})?\s*\)?\s*\.\s*(ShowDialog|Show)\s*\(')) {
        $type = $m.Groups[1].Value
        if ($viewNames -notcontains $type) { continue }
        $mode = if ($m.Groups[4].Value -eq 'ShowDialog') { 'modal' } else { 'modeless' }
        $navigation.Add([pscustomobject]@{ from = $from; to = $type; mode = $mode; owner = [bool]($m.Groups[3].Value -match '\bOwner\s*='); file = $rel[$f]; line = Get-LineAt $t $m.Index })
    }
    foreach ($m in [regex]::Matches($t, '\.Navigate\s*\(\s*new\s+(?:Uri\s*\(\s*"(?:[^"]*/)?(\w+)\.xaml"|(\w+)\s*[({])')) {
        $type = if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }
        $hit = $views | Where-Object { $_.name -eq $type -or [IO.Path]::GetFileNameWithoutExtension($_.file) -eq $type } | Select-Object -First 1
        if (-not $hit) { continue }
        $navigation.Add([pscustomobject]@{ from = $from; to = $hit.name; mode = 'navigate'; owner = $false; file = $rel[$f]; line = Get-LineAt $t $m.Index })
    }
    # A view created here but shown elsewhere (factory, window holder, DI): record that it is created.
    foreach ($m in [regex]::Matches($t, '\bnew\s+(\w+)\s*[({]')) {
        $type = $m.Groups[1].Value
        if ($viewNames -notcontains $type -or $type -eq $from) { continue }
        $line = Get-LineAt $t $m.Index
        if ($navigation | Where-Object { $_.file -eq $rel[$f] -and $_.to -eq $type -and $_.line -eq $line }) { continue }
        $navigation.Add([pscustomobject]@{ from = $from; to = $type; mode = 'created'; owner = [bool]($t.Substring($m.Index, [Math]::Min(200, $t.Length - $m.Index)) -match '^[^;]*\bOwner\s*='); file = $rel[$f]; line = $line })
    }
}
foreach ($f in $docs.Keys) {
    if (-not $viewByFile.ContainsKey($f)) { continue }
    foreach ($el in $docs[$f].Root.Descendants()) {
        if ($el.Name.LocalName -notin 'Frame', 'NavigationWindow') { continue }
        $s = Get-Attr $el 'Source'
        if (-not $s) { continue }
        $type = [IO.Path]::GetFileNameWithoutExtension($s)
        $hit = $views | Where-Object { [IO.Path]::GetFileNameWithoutExtension($_.file) -eq $type } | Select-Object -First 1
        if ($hit) { $navigation.Add([pscustomobject]@{ from = $viewByFile[$f].name; to = $hit.name; mode = 'navigate'; owner = $false; file = $rel[$f]; line = Get-XLine $el }) }
    }
}
$navigation = Sort-ByFileLine $navigation 'to'

# ---------------------------------------------------------------------------------------------------------------
# Model classes, validation, data providers
# ---------------------------------------------------------------------------------------------------------------

$modelClasses = [System.Collections.Generic.List[object]]::new()
$validationRules = [System.Collections.Generic.List[object]]::new()
$KnownBases = 'INotifyPropertyChanged|INotifyDataErrorInfo|IDataErrorInfo|ObservableCollection<[^>]+>|ObservableObject|ObservableValidator|ViewModelBase|BindableBase|ReactiveObject'
foreach ($f in $csFiles) {
    $t = Get-Text $f
    foreach ($m in [regex]::Matches($t, '\bclass\s+(\w+)(?:<[^>]*>)?\s*(?::\s*([^{\n]+))?')) {
        $name = $m.Groups[1].Value
        $bases = $m.Groups[2].Value.Trim()
        if ($viewNames -contains $name) { continue }
        if ($bases -match '(^|[\s,.])ValidationRule\b') {
            $literals = foreach ($l in [regex]::Matches($t, '(?<![$\w])@"((?:[^"]|"")*)"|(?<![$@\w])"((?:[^"\\\n]|\\.)*)"')) {
                $val = if ($l.Groups[1].Success) { $l.Groups[1].Value.Replace('""', '"') } else { $l.Groups[2].Value }
                if ($t -match '\bRegex\b' -and $val -match '\\[wdsbWDS]|\[[^\]]+\]|\(\?|[+*]\)|\)\*') {
                    [pscustomobject]@{ pattern = $val; line = Get-LineAt $t $l.Index
                        anchored = [bool](($val.StartsWith('^') -or $val.StartsWith('\A')) -and ($val.EndsWith('$') -or $val.EndsWith('\z'))) }
                }
            }
            $validationRules.Add([pscustomobject]@{ name = $name; file = $rel[$f]; line = Get-LineAt $t $m.Index; regexes = @($literals); usages = @() })
            continue
        }
        $known = @([regex]::Matches($bases, $KnownBases) | ForEach-Object { $_.Value })
        $kind = $null
        if ($name -match 'ViewModel$' -or ($known -match 'ObservableObject|ObservableValidator|ViewModelBase|BindableBase|ReactiveObject')) { $kind = 'view-model' }
        elseif ($known -match '^ObservableCollection') { $kind = 'collection' }
        elseif ($known.Count -gt 0) { $kind = 'model' }
        if (-not $kind) { continue }
        $modelClasses.Add([pscustomobject]@{ name = $name; kind = $kind; bases = @($known); file = $rel[$f]; line = Get-LineAt $t $m.Index })
    }
}
$modelClasses = Sort-ByFileLine $modelClasses 'name'
$modelNames = @($modelClasses | ForEach-Object { $_.name })
$ruleByName = @{}
foreach ($r in $validationRules) { $ruleByName[$r.name] = $r }

$validationMechanisms = [System.Collections.Generic.List[object]]::new()
foreach ($f in $docs.Keys) {
    foreach ($el in $docs[$f].Root.Descendants()) {
        $ln = $el.Name.LocalName
        if ($ruleByName.ContainsKey($ln) -and $el.Parent -and $el.Parent.Name.LocalName.EndsWith('.ValidationRules')) {
            $binding = $el.Parent.Parent
            $bindPath = if ($binding) { Get-Attr $binding 'Path' } else { $null }
            $control = if ($binding -and $binding.Parent) { $binding.Parent.Parent } else { $null }
            $cname = $null
            if ($control) {
                $cname = Get-XAttr $control 'Name'
                if (-not $cname) { $cname = Get-Attr $control 'Name' }
                if (-not $cname) { $cname = Get-Attr $control 'AutomationProperties.Name' }
            }
            $props = @($el.Attributes() | Where-Object { $_.Name.NamespaceName -eq '' } | ForEach-Object { "$($_.Name.LocalName)=$($_.Value)" })
            $r = $ruleByName[$ln]
            $owner = if ($viewByFile.ContainsKey($f)) { $viewByFile[$f].name } else { $rel[$f] }
            $r.usages = @($r.usages) + [pscustomobject]@{ view = $owner; path = $bindPath; control = $cname; properties = $props; file = $rel[$f]; line = Get-XLine $el }
        }
    }
    $t = Get-Text $f
    foreach ($m in [regex]::Matches($t, '(ValidatesOnDataErrors|ValidatesOnNotifyDataErrors|ValidatesOnExceptions)\s*=\s*"?True', 'IgnoreCase')) {
        $validationMechanisms.Add([pscustomobject]@{ kind = $m.Groups[1].Value; file = $rel[$f]; line = Get-LineAt $t $m.Index })
    }
}
foreach ($r in $validationRules) { $r.usages = Sort-ByFileLine $r.usages }
$validationRules = Sort-ByFileLine $validationRules 'name'
$validationMechanisms = Sort-ByFileLine $validationMechanisms 'kind'

function Get-Record($El) {
    $attrs = [ordered]@{}
    foreach ($a in $El.Attributes()) { if ($a.Name.NamespaceName -eq '' -and $a.Name.LocalName -ne 'xmlns') { $attrs[$a.Name.LocalName] = $a.Value } }
    $txt = if (-not $El.HasElements) { Get-CleanText $El.Value } else { '' }
    if ($txt) { $attrs['(text)'] = $txt }
    return [pscustomobject]@{ element = $El.Name.LocalName; values = $attrs }
}

$dataProviders = [System.Collections.Generic.List[object]]::new()
foreach ($f in $docs.Keys) {
    foreach ($el in $docs[$f].Root.Descendants()) {
        $ln = $el.Name.LocalName
        $key = Get-XAttr $el 'Key'
        $records = @(); $count = 0; $kind = $null; $detail = [ordered]@{}
        if ($ln -eq 'XmlDataProvider') {
            $kind = 'XmlDataProvider'
            $detail['xpath'] = Get-Attr $el 'XPath'; $detail['source'] = Get-Attr $el 'Source'
            $xdata = $el.Elements() | Where-Object { $_.Name.LocalName -eq 'XData' } | Select-Object -First 1
            if ($xdata) {
                $island = $xdata.Elements() | Select-Object -First 1
                if ($island) { $all = @($island.Elements()); $count = $all.Count; $records = @($all | Select-Object -First 20 | ForEach-Object { Get-Record $_ }) }
            }
        }
        elseif ($ln -eq 'ObjectDataProvider') {
            $kind = 'ObjectDataProvider'
            $detail['objectType'] = Get-Attr $el 'ObjectType'; $detail['methodName'] = Get-Attr $el 'MethodName'
        }
        elseif ($ln -eq 'Array' -and $el.Name.NamespaceName -eq $XamlNs) {
            $kind = 'x:Array'; $detail['type'] = Get-Attr $el 'Type'
            $all = @($el.Elements()); $count = $all.Count; $records = @($all | Select-Object -First 20 | ForEach-Object { Get-Record $_ })
        }
        elseif ($modelNames -contains $ln -and $key -and -not $ln.Contains('.')) {
            $kind = 'inline object'; $detail['type'] = $ln
            $top = Get-Record $el
            $detail['values'] = $top.values
            $all = @($el.Elements() | Where-Object { $_.Name.LocalName.Contains('.') } | ForEach-Object { $_.Elements() })
            $count = $all.Count; $records = @($all | Select-Object -First 20 | ForEach-Object { Get-Record $_ })
        }
        if (-not $kind) { continue }
        if (-not $key) { $key = "(no key, line $(Get-XLine $el))" }
        $usedBy = @(foreach ($v in $views) {
                if ([regex]::IsMatch((Get-Text $v._full), "(Static|Dynamic)Resource\s+$([regex]::Escape($key))\s*[},]")) { $v.name }
            })
        $dataProviders.Add([pscustomobject]@{ key = $key; kind = $kind; detail = $detail; count = $count; records = $records
                usedBy = Get-OrdinalSorted $usedBy; file = $rel[$f]; line = Get-XLine $el })
    }
}
$dataProviders = Sort-ByFileLine $dataProviders 'key'

# ---------------------------------------------------------------------------------------------------------------
# Persistence and gap hints
# ---------------------------------------------------------------------------------------------------------------

$PersistencePatterns = [ordered]@{
    'file'             = '\bFile\.(Read|Write|Open|Create|Append)\w*\s*\(|\bnew\s+(StreamWriter|StreamReader|FileStream)\b'
    'database'         = '\b(SqlConnection|SqliteConnection|NpgsqlConnection|OracleConnection|MySqlConnection|DbContext)\b'
    'http'             = '\bHttpClient\b|\bWebClient\b|\bHttpWebRequest\b'
    'settings'         = '\bSettings\.Default\b'
    'isolated-storage' = '\bIsolatedStorage\w*\b'
    'registry'         = '\bRegistry\.(CurrentUser|LocalMachine)\b|\bRegistryKey\.OpenBaseKey\b|\.(Open|Create)SubKey\s*\('
    'app-data'         = '\.(Local|Roaming)Settings\b|\bSpecialFolder\.(Local)?ApplicationData\b'
    'serialization'    = '\b(XmlSerializer|BinaryFormatter|DataContractSerializer)\b|\bJsonSerializer\.(Serialize|Deserialize)\b|\bJsonConvert\.(Serialize|Deserialize)Object\b'
}
$persistence = [System.Collections.Generic.List[object]]::new()
foreach ($f in $csFiles) {
    $lines = (Get-Text $f) -split "`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        # Skip comments and using directives (not using statements: "using (var key = Registry...)" counts).
        if ($l -match '^\s*(//|\*|using\s+(static\s+)?[\w.]+(\s*=\s*[\w.<>]+)?\s*;)') { continue }
        foreach ($k in $PersistencePatterns.Keys) {
            $m = [regex]::Match($l, $PersistencePatterns[$k])
            if ($m.Success) { $persistence.Add([pscustomobject]@{ kind = $k; match = $m.Value.Trim(); file = $rel[$f]; line = $i + 1 }) }
        }
    }
}
$persistence = Sort-ByFileLine $persistence 'kind'

$gapHints = [System.Collections.Generic.List[object]]::new()
foreach ($g in ($accessKeys | Where-Object { $_.duplicate } | Group-Object -Property { "$($_.view)|$($_.scope)|$($_.key)" })) {
    $first = $g.Group[0]
    $labels = (@($g.Group | ForEach-Object { $_.label }) -join "', '")
    $scopeText = if ($first.scope -eq 'window') { '' } else { " ($($first.scope))" }
    $gapHints.Add([pscustomobject]@{ kind = 'duplicate-access-key'; file = $first.file; line = $first.line
            text = "Alt+$($first.key) is used twice or more in $($first.view)$scopeText`: '$labels'." })
}
foreach ($app in $apps) {
    foreach ($r in $app._refs) {
        $target = $projects | Where-Object { $_._full -eq $r } | Select-Object -First 1
        if (-not $target -or $target.testFramework) { continue }
        $names = @($target.assemblyName, $target.rootNamespace, $target.name) | Select-Object -Unique
        $used = $false
        foreach ($f in ($src | Where-Object { $_.StartsWith($app._dir) })) {
            $t = Get-Text $f
            foreach ($n in $names) { if ($t -match "\b$([regex]::Escape($n))\b") { $used = $true; break } }
            if ($used) { break }
        }
        if (-not $used) {
            $gapHints.Add([pscustomobject]@{ kind = 'unused-project'; file = $app.file; line = 1
                    text = "$($app.name) references $($target.name), but no source file of $($app.name) names $($names -join ' or ')." })
        }
    }
}
foreach ($f in $csFiles) {
    $t = Get-Text $f
    foreach ($m in [regex]::Matches($t, 'void\s+(\w+)\s*\(\s*object\s+\w+\s*,\s*[\w.]*EventArgs\s+\w+\s*\)\s*\{\s*\}')) {
        $gapHints.Add([pscustomobject]@{ kind = 'empty-handler'; file = $rel[$f]; line = Get-LineAt $t $m.Index
                text = "Event handler $($m.Groups[1].Value) has an empty body." })
    }
}
foreach ($r in $validationRules) {
    foreach ($x in $r.regexes) {
        if (-not $x.anchored) {
            $gapHints.Add([pscustomobject]@{ kind = 'unanchored-regex'; file = $r.file; line = $x.line
                    text = "$($r.name) uses a regular expression without ^ and $ anchors, so a value that only contains a match passes." })
        }
    }
}
foreach ($f in $src) {
    $lines = (Get-Text $f) -split "`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $m = [regex]::Match($lines[$i], '(//|<!--|/\*|^\s*\*).*?\b(TODO|HACK|FIXME)\b[:\s]*(.*)')
        if ($m.Success) {
            $note = (Get-CleanText ($m.Groups[3].Value -replace '-->\s*$', '' -replace '\*/\s*$', ''))
            $gapHints.Add([pscustomobject]@{ kind = 'marker'; file = $rel[$f]; line = $i + 1; text = "$($m.Groups[2].Value): $note" })
        }
    }
}
$gapHints = Sort-ByFileLine $gapHints 'kind'

# ---------------------------------------------------------------------------------------------------------------
# Inventory JSON
# ---------------------------------------------------------------------------------------------------------------

function Select-Public($Obj) {
    $o = [ordered]@{}
    foreach ($p in $Obj.PSObject.Properties) { if (-not $p.Name.StartsWith('_')) { $o[$p.Name] = $p.Value } }
    return $o
}

$inventory = [ordered]@{
    schemaVersion   = 1
    generator       = 'New-WpfSystemMd.ps1'
    root            = $RepoName
    projects        = @($projects | ForEach-Object { Select-Public $_ })
    startup         = $startup
    views           = @($views | ForEach-Object { Select-Public $_ })
    navigation      = @($navigation)
    commands        = @($commands)
    keyBindings     = Sort-ByFileLine $xamlGestures
    menus           = @($menus)
    accessKeys      = @($accessKeys)
    validationRules = @($validationRules)
    validationMechanisms = @($validationMechanisms)
    dataProviders   = @($dataProviders)
    modelClasses    = @($modelClasses)
    persistence     = @($persistence)
    gapHints        = @($gapHints)
    parseErrors     = Sort-ByFileLine $parseErrors
}
$json = ($inventory | ConvertTo-Json -Depth 12) -replace "`r`n", "`n"

# ---------------------------------------------------------------------------------------------------------------
# system.md skeleton
# ---------------------------------------------------------------------------------------------------------------

$md = [System.Collections.Generic.List[string]]::new()
function Add-Line([string] $Line = '') { $md.Add($Line) }
function Add-Fill([string] $What, [string[]] $Sources) {
    $s = (Get-OrdinalSorted @($Sources)) -join ', '
    if (-not $s) { $s = 'docs/wpf-inventory.json' }
    $md.Add("<!-- FILL: $What; sources: $s -->")
}
function Q([string] $s) { return "``$s``" }
function At($o) { return (Q "$($o.file):$($o.line)") }
function Format-Record($r) {
    $vals = @(foreach ($k in $r.values.Keys) { if ($k -eq '(text)') { $r.values[$k] } else { "$k=$($r.values[$k])" } })
    return "$($r.element): $($vals -join ', ')"
}
function Get-CodeBehind($View) {
    $hits = @($csFiles | Where-Object { (Get-ClassOf $_) -eq $View.name } | ForEach-Object { $rel[$_] })
    return , (@($View.file) + $hits)
}

$appName = if ($apps.Count -eq 1) { $apps[0].name } else { $RepoName }
$startupView = if ($startup) { $startup.view } else { $null }

Add-Line "# System Overview - $appName (WPF)"
Add-Line
Add-Line '<!-- Generated by New-WpfSystemMd.ps1 from docs/wpf-inventory.json. Facts are filled in; every FILL comment is'
Add-Line '     work for the agent that follows docs/system-md-fill.md. Remove each FILL comment once it is answered. -->'
Add-Line
Add-Line 'Capability inventory for this repository, derived from the code as it stands. Each capability ID is the folder'
Add-Line 'name of its baseline spec, `openspec/specs/<capability-id>/spec.md`. The specs are the detailed source of truth.'
Add-Line 'This file is the overview.'
Add-Line
Add-Line '## Naming convention'
Add-Line
Add-Line '- Capability IDs are **kebab-case**: lowercase ASCII, words joined by `-`, no underscores, dots, or digits at the'
Add-Line '  start.'
Add-Line '- Name the **behavior or domain**, not the class or window.'
Add-Line '- Use a noun phrase of 2-3 words, starting with the domain word.'
Add-Line '- Each ID covers one cohesive set of requirements. Cross-cutting concerns such as validation and accessibility get'
Add-Line '  their own ID instead of being repeated.'
Add-Line '- Change names (in `openspec/changes/`) are also kebab-case, but start with a verb.'
Add-Line
Add-Line '## Solution layout'
Add-Line

$box = [System.Collections.Generic.List[string]]::new()
foreach ($p in ($projects | Where-Object { -not $_.testFramework })) {
    $refs = if (@($p.references).Count -gt 0) { "; references $(@($p.references) -join ', ')" } else { '' }
    $box.Add("$($p.name)  ($($p.outputType), $($p.targetFramework), assembly $($p.assemblyName)$refs)")
}
$box.Add('')
if ($startup) { $box.Add("Startup: $($startup.view)  ($(if ($startup.how -eq 'code') { 'first view created by the Application class; it may start hidden' } else { $startup.how }), $($startup.file))") } else { $box.Add('Startup: <not found>') }
foreach ($n in $navigation) { $box.Add("  $($n.from) --$($n.mode)--> $($n.to)") }
$unreached = @($views | Where-Object { $_.name -ne $startupView } |
    Where-Object { $vn = $_.name; -not ($navigation | Where-Object { $_.to -eq $vn }) } | ForEach-Object { $_.name })
if ($unreached.Count -gt 0) { $box.Add("  (no edge found to: $($unreached -join ', '))") }
if ($dataProviders.Count -gt 0) {
    $box.Add('')
    foreach ($d in $dataProviders) {
        $users = if (@($d.usedBy).Count -gt 0) { " -> $(@($d.usedBy) -join ', ')" } else { '' }
        $box.Add("Data: $($d.key) ($($d.kind), $($d.count) records)$users")
    }
}
$mc = Get-OrdinalSorted @($modelClasses | ForEach-Object { $_.name })
if ($mc.Count -gt 0) { $box.Add(''); $box.Add("Model: $($mc -join ', ')") }
if ($validationRules.Count -gt 0) { $box.Add("Validation: $(@($validationRules | ForEach-Object { $_.name }) -join ', ')") }
# Wrap long lines at ", " so the box stays at most 100 columns wide; continuation lines are indented.
$MaxBox = 96
$box = @(foreach ($l in $box) {
        $l = ConvertTo-Ascii $l
        while ($l.Length -gt $MaxBox) {
            $cut = $l.LastIndexOf(', ', $MaxBox - 1)
            if ($cut -lt 10) { $cut = $MaxBox - 1 }
            $l.Substring(0, $cut + 1).TrimEnd()
            $l = '    ' + $l.Substring($cut + 1).TrimStart()
        }
        $l
    })
$w = ($box | Measure-Object -Property Length -Maximum).Maximum
Add-Line '```'
Add-Line ('+' + ('-' * ($w + 2)) + '+')
foreach ($l in $box) { Add-Line ('| ' + $l.PadRight($w) + ' |') }
Add-Line ('+' + ('-' * ($w + 2)) + '+')
Add-Line '```'
Add-Line
if ($persistence.Count -eq 0) {
    Add-Line 'Persistence: none found by the scan (no file, database, HTTP, settings, registry or serializer calls).'
}
else {
    Add-Line 'Persistence calls found by the scan:'
    foreach ($p in $persistence) { Add-Line "- $($p.kind): $(Q $p.match) at $(At $p)" }
}
Add-Fill 'confirm persistence: where data comes from at startup and whether anything is saved; state it in one sentence' @($persistence | ForEach-Object { $_.file })
Add-Line
if ($dataProviders.Count -gt 0) {
    Add-Line '### Inline data'
    Add-Line
    Add-Line 'Data declared in XAML resources: seed values the app starts with, or static tables such as themes.'
    Add-Line
    foreach ($d in $dataProviders) {
        $extra = @(foreach ($k in $d.detail.Keys) { if ($k -ne 'values' -and $d.detail[$k]) { "$k ``$($d.detail[$k])``" } })
        $extraText = if ($extra.Count -gt 0) { ', ' + ($extra -join ', ') } else { '' }
        Add-Line "- $(Q $d.key) ($($d.kind) at $(At $d), $($d.count) records$extraText):"
        if ($d.detail.Contains('values') -and $d.detail['values'].Count -gt 0) {
            Add-Line "  - values: $(@(foreach ($k in $d.detail['values'].Keys) { "$k=$($d.detail['values'][$k])" }) -join ', ')"
        }
        foreach ($r in $d.records) { Add-Line "  - $(Format-Record $r)" }
        if ($d.count -gt @($d.records).Count) { Add-Line "  - ... and $($d.count - @($d.records).Count) more" }
    }
    Add-Line
}

# Candidate capabilities.
$caps = [System.Collections.Generic.List[object]]::new()
$shellSources = @()
if ($appXaml) { $shellSources += $rel[$appXaml] }
if ($startupView -and $viewByName.ContainsKey($startupView)) { $shellSources += Get-CodeBehind $viewByName[$startupView] }
$caps.Add([pscustomobject]@{ id = 'application-shell'; kind = 'shell'
        summary = "Startup window $(if ($startupView) { Q $startupView } else { '<not found>' }), $($menus.Count) menu items, $($commands.Count) commands"
        sources = $shellSources; ref = $null })
foreach ($v in $views) {
    if ($v.name -eq $startupView) { continue }
    $base = $v.name -replace '(DialogBox|Dialog|Window|View|Page|UserControl|Control)$', ''
    $id = ConvertTo-Kebab $(if ($base) { $base } else { $v.name })
    $opened = @($navigation | Where-Object { $_.to -eq $v.name } | ForEach-Object { "$($_.from) ($($_.mode))" })
    $how = if ($opened.Count -gt 0) { ", opened from $($opened -join ', ')" } else { '' }
    $caps.Add([pscustomobject]@{ id = $id; kind = 'view'; summary = "$($v.kind) $(Q $v.name)$how"; sources = Get-CodeBehind $v; ref = $v })
}
if ($validationRules.Count -gt 0) {
    $caps.Add([pscustomobject]@{ id = 'input-validation'; kind = 'validation'
            summary = "$($validationRules.Count) validation rules: $(@($validationRules | ForEach-Object { $_.name }) -join ', ')"
            sources = @($validationRules | ForEach-Object { $_.file }); ref = $null })
}
$akViews = @($accessKeys | ForEach-Object { $_.view } | Select-Object -Unique)
$autoTotal = ($views | Measure-Object -Property automationNames -Sum).Sum
if ($akViews.Count -gt 0 -or $autoTotal -gt 0) {
    $caps.Add([pscustomobject]@{ id = 'ui-accessibility'; kind = 'a11y'
            summary = "Access keys in $($akViews.Count) views, $autoTotal automation names"
            sources = @($views | ForEach-Object { $_.file }); ref = $null })
}
foreach ($d in $dataProviders) {
    if (@($d.usedBy).Count -lt 2) { continue }
    $caps.Add([pscustomobject]@{ id = ConvertTo-Kebab $d.key; kind = 'data'
            summary = "$($d.kind) $(Q $d.key) shared by $(@($d.usedBy) -join ', ')"; sources = @($d.file); ref = $d })
}

Add-Line '## Capability map'
Add-Line
Add-Line '| # | Capability ID | Summary | Main sources |'
Add-Line '|---|---------------|---------|--------------|'
$i = 0
foreach ($c in $caps) {
    $i++
    $srcText = ((Get-OrdinalSorted @($c.sources)) | ForEach-Object { Q $_ }) -join ', '
    Add-Line "| $i | $(Q $c.id) (candidate) | $($c.summary) | $srcText |"
}
Add-Line
Add-Fill 'confirm, merge, rename or split the candidate capabilities (name behavior, not windows); replace each summary with one line of behavior; account for every view, command, rule and data provider in docs/wpf-inventory.json' @('docs/wpf-inventory.json')
Add-Line
Add-Line '## Capabilities'
Add-Line

function Add-ViewFacts($v) {
    $facts = @("$($v.kind) in $(Q $v.file)")
    if ($v.title) { $facts += "title `"$($v.title)`"" }
    foreach ($k in 'width', 'height', 'minWidth', 'minHeight', 'sizeToContent', 'startupLocation') { if ($v.$k) { $facts += "$k $($v.$k)" } }
    Add-Line "- $($facts -join '; ')."
    foreach ($n in ($navigation | Where-Object { $_.to -eq $v.name })) {
        Add-Line "- Opened by $(Q $n.from) as $($n.mode)$(if ($n.owner) { ', owner set' }) at $(At $n)."
    }
    foreach ($n in ($navigation | Where-Object { $_.from -eq $v.name })) {
        Add-Line "- Opens $(Q $n.to) as $($n.mode)$(if ($n.owner) { ', owner set' }) at $(At $n)."
    }
    if ($v.defaultButton) { Add-Line "- Default button (Enter): `"$($v.defaultButton)`"." }
    if ($v.cancelButton) { Add-Line "- Cancel button (Esc): `"$($v.cancelButton)`"." }
    $ak = @($accessKeys | Where-Object { $_.view -eq $v.name -and $_.scope -eq 'window' } | ForEach-Object { "Alt+$($_.key) ($($_.label))" })
    if ($ak.Count -gt 0) { Add-Line "- Access keys: $($ak -join ', ')." }
    if (@($v.eventHandlers).Count -gt 0) { Add-Line "- Event handlers: $(@($v.eventHandlers) -join '; ')." }
    $vr = @(foreach ($r in $validationRules) { foreach ($u in $r.usages) { if ($u.view -eq $v.name) { "$(Q $u.path) -> $($r.name)$(if (@($u.properties).Count) { ' (' + (@($u.properties) -join ', ') + ')' })" } } })
    if ($vr.Count -gt 0) { Add-Line "- Validated bindings: $($vr -join '; ')." }
    $ds = @($dataProviders | Where-Object { @($_.usedBy) -contains $v.name } | ForEach-Object { Q $_.key })
    if ($ds.Count -gt 0) { Add-Line "- Data used: $($ds -join ', ')." }
}

$i = 0
foreach ($c in $caps) {
    $i++
    Add-Line "### $i. $(Q $c.id) (candidate)"
    switch ($c.kind) {
        'shell' {
            if ($startup) { Add-Line "- Starts on $(Q $startup.view) ($($startup.how) at $(At $startup))." }
            if ($startupView -and $viewByName.ContainsKey($startupView)) { Add-ViewFacts $viewByName[$startupView] }
            if ($menus.Count -gt 0) {
                Add-Line '- Menus:'
                foreach ($m in $menus) {
                    $g = if ($m.gesture) { " ($($m.gesture))" } else { '' }
                    $target = if ($m.command) { " -> command $(Q $m.command)" } elseif ($m.click) { " -> handler $(Q $m.click)" } else { '' }
                    Add-Line "  - $($m.view): $($m.path)$g$target at $(At $m)"
                }
            }
            if ($commands.Count -gt 0) {
                Add-Line '- Commands:'
                foreach ($cmd in $commands) {
                    $t = if ($cmd.text) { " `"$(Remove-AccessMarker $cmd.text)`"" } else { '' }
                    $g = if (@($cmd.gestures).Count -gt 0) { ", gesture $(@($cmd.gestures) -join ', ')" } else { '' }
                    $u = if (@($cmd.usedIn).Count -gt 0) { ", used at $((@($cmd.usedIn) | ForEach-Object { Q $_ }) -join ', ')" } else { '' }
                    Add-Line "  - $(Q $cmd.name)$t ($($cmd.kind)) defined at $(At $cmd)$g$u"
                }
            }
            Add-Fill 'what each command and menu item does when run (read the handlers), and what the startup window shows' $c.sources
        }
        'view' {
            $v = $c.ref
            Add-ViewFacts $v
            Add-Fill "behavior of $($v.name): what the user sees, what each control and button does, the values it shows, and what happens on close" $c.sources
        }
        'validation' {
            foreach ($r in $validationRules) {
                Add-Line "- $(Q $r.name) at $(At $r)."
                foreach ($x in $r.regexes) { Add-Line "  - Pattern $(Q $x.pattern) (line $($x.line), $(if ($x.anchored) { 'anchored' } else { 'not anchored' }))." }
                foreach ($u in $r.usages) {
                    $p = if (@($u.properties).Count) { ' with ' + (@($u.properties) -join ', ') } else { '' }
                    Add-Line "  - Used in $($u.view) on $(Q $u.path)$(if ($u.control) { " ($($u.control))" })$p at $(At $u)."
                }
            }
            foreach ($m in $validationMechanisms) { Add-Line "- $($m.kind) at $(At $m)." }
            Add-Fill 'exactly which values each rule accepts and rejects, its error message, what the user sees on invalid input, and whether an invalid value reaches the model' $c.sources
        }
        'a11y' {
            foreach ($v in $views) {
                $ak = @($accessKeys | Where-Object { $_.view -eq $v.name } | ForEach-Object {
                        "Alt+$($_.key) ($($_.label)$(if ($_.scope -ne 'window') { ", $($_.scope)" }))$(if ($_.duplicate) { ' DUPLICATE' })" })
                Add-Line "- $(Q $v.name): $($v.automationNames) automation names, $($v.toolTips) tooltips, $($v.systemColors) SystemColors references$(if ($ak.Count) { '; access keys ' + ($ak -join ', ') })."
            }
            $dupText = if ($accessKeys | Where-Object { $_.duplicate } | Select-Object -First 1) { 'what each duplicate access key does, ' } else { '' }
            Add-Fill "keyboard navigation and tab order, $($dupText)tooltips and high-contrast behavior" $c.sources
        }
        'data' {
            $d = $c.ref
            Add-Line "- $($d.kind) $(Q $d.key) at $(At $d), $($d.count) records, used by $(@($d.usedBy) -join ', ') (see Inline data)."
            Add-Fill "how $($d.key) is shared between views and when a change in one view shows in another" $c.sources
        }
    }
    Add-Line
}

Add-Line '## Gaps and inconsistencies to settle in the specs'
Add-Line
Add-Line 'These are places where it is unclear what the system *should* do. Decide the spec first.'
Add-Line
$i = 0
foreach ($g in $gapHints) {
    $i++
    Add-Line "$i. **Possible gap ($($g.kind)).** $($g.text) $(At $g)"
    Add-Fill 'confirm whether this is a real gap and describe its effect on the user, or delete this item' @($g.file)
}
if ($parseErrors.Count -gt 0) {
    foreach ($p in $parseErrors) { $i++; Add-Line "$i. **XAML not parsed.** $(At $p): $($p.message)" }
}
Add-Fill 'add the gaps found while reading the code: behavior that looks unintended, stale totals, cancel that does not cancel, decorative controls' @('docs/wpf-inventory.json')
Add-Line
Add-Line '## Next steps'
Add-Line
Add-Line '- [ ] Baseline specs in `openspec/specs/<capability-id>/spec.md`, one per capability above, describing current'
Add-Line '  behavior as is (gaps included).'
Add-Line '- [ ] Characterization tests, one per scenario, named `"<capability> / <Scenario>"`.'
Add-Line '- [ ] One change per gap, in its own kebab-case folder.'
Add-Line
Add-Line '### Unverified at runtime'
Add-Line
Add-Fill 'list what the code does not settle and must be checked by running the app' @('docs/wpf-inventory.json')

$systemMd = ($md -join "`n").TrimEnd("`n") + "`n"

# ---------------------------------------------------------------------------------------------------------------
# Fill instructions
# ---------------------------------------------------------------------------------------------------------------

$fillMd = @'
# Filling docs/system.md

`docs/system.md` was generated by `New-WpfSystemMd.ps1`. The facts in it come from `docs/wpf-inventory.json`, each with
`file:line` evidence. Every `<!-- FILL: ...; sources: ... -->` comment is a question only reading the code can answer.
Your job is to answer all of them. Ask the agent: "follow docs/system-md-fill.md".

## Rules

1. Read `docs/wpf-inventory.json` first. It is the checklist: every view, command, menu item, validation rule and data
   provider in it must appear in the capability map, or the map must say why it is left out. Model classes are
   accounted for by group (for example "audio data model"), not one by one.
2. Answer each FILL comment from the files it names as `sources`, and open more files when you need them: `sources`
   is where to start, not a limit. Write the answer in place of the comment, as short bullets. Name the source as
   `file:line` when a reader would want to check.
3. Keep the generated facts. When you merge, split or rename capabilities (rule 4), move each fact to the section it
   now belongs to; drop a fact only when it repeats another. If a generated fact is wrong, fix it and add one line to
   an "Inventory corrections" list at the end of the file (what the scan said, what is true, `file:line`).
4. Turn the candidate capabilities into the final map: merge, split or rename them. IDs are kebab-case noun phrases
   that name behavior (`order-entry`, not `main-window`). Remove the `(candidate)` marks. A second executable that
   is a developer tool, and plug-ins or add-ons, get one short capability each that says what they are; mark a tool
   that should not be migrated as such.
5. Startup: an app that lives in the tray or starts hidden has no startup window. Say what the user sees first
   (tray icon, first-run dialog) and correct the generated startup line.
6. Be exact where a reader will ask: seed values, which window a shortcut or button opens and whether it is modal,
   which value is kept after invalid input, what a message says. Copy values, don't paraphrase them; take message
   text from the neutral (default-language) resource file.
7. Describe the behavior as it is. A bug is a gap: describe it under "Gaps", don't fix it and don't hide it.
8. Anything the code does not settle (timing, rendering, focus, what the OS does) goes under "Unverified at runtime".
   Never guess.
9. "Inline data" may hold real names, emails or numbers. Replace personal data with placeholders before you commit.
   If it holds only static resources (themes, colors), say so in one line instead of listing them.
10. Stay at overview level: one section per capability, at most about 15 bullets each. Details belong in the specs.
11. Use ASCII only in diagrams.
12. Done means: no `FILL:` is left in `docs/system.md` (`Select-String -Path docs/system.md -Pattern 'FILL:'` or
    `grep -n 'FILL:' docs/system.md` finds nothing), and every inventory item is accounted for.

## Check

If `evals/system-md/eval.yaml` exists, run it with vally. Each stimulus asks a question that `docs/system.md` alone
must answer; its expected answer comes from the inventory:

```
vally eval --eval-spec evals/system-md/eval.yaml --output-dir evals/results
```
'@ -replace "`r`n", "`n"
$fillMd = $fillMd.TrimEnd("`n") + "`n"

# ---------------------------------------------------------------------------------------------------------------
# Eval (optional)
# ---------------------------------------------------------------------------------------------------------------

function ConvertTo-YamlString([string] $s) { return '"' + $s.Replace('\', '\\').Replace('"', '\"') + '"' }

$stimuli = [System.Collections.Generic.List[object]]::new()
function Add-Stimulus([string] $Name, [string] $Question, [string] $Ending, [string] $Expect, [string] $Rubric) {
    $stimuli.Add([pscustomobject]@{ name = $Name; question = $Question; ending = $Ending; expect = $Expect; rubric = $Rubric })
}
if ($startup -and $startup.how -eq 'StartupUri') {
    Add-Stimulus 'startup-window' 'Which window does the app open when it starts?' 'STARTUP=<window class name>' "STARTUP=$($startup.view)" "The answer names $($startup.view) as the window that opens at startup."
}
$gc = $commands | Where-Object { @($_.gestures).Count -gt 0 } | Select-Object -First 1
if ($gc) {
    $label = if ($gc.text) { Remove-AccessMarker $gc.text } else { $gc.name }
    $label = $label.TrimEnd('.')
    Add-Stimulus 'key-gesture' "What happens when the user presses $($gc.gestures[0])?" 'COMMAND=<the command or menu text it runs, without the access-key underscore>' "COMMAND=$label" "The answer says that $($gc.gestures[0]) runs the $label command."
}
$me = $navigation | Where-Object { $_.mode -eq 'modal' } | Select-Object -First 1
if ($me) {
    Add-Stimulus 'modal-dialog' "Which window does $($me.from) open as a modal dialog?" 'MODAL=<window class name>' "MODAL=$($me.to)" "The answer names $($me.to) and says it is modal, so $($me.from) can't be used until it closes."
}
if ($validationRules.Count -gt 0) {
    $names = @($validationRules | ForEach-Object { $_.name })
    Add-Stimulus 'validation-rules' 'Which validation rules does the app define?' 'RULES=<class names, comma-separated>' $names[0] "The answer names exactly these rules: $($names -join ', ')."
}
$dup = $accessKeys | Where-Object { $_.duplicate } | Select-Object -First 1
if ($dup) {
    Add-Stimulus 'duplicate-access-key' "In $($dup.view), which access key is assigned to more than one control?" 'DUPLICATE=Alt+<key>' "DUPLICATE=Alt+$($dup.key)" "The answer says Alt+$($dup.key) is assigned twice in $($dup.view)."
}
$kinds = Get-OrdinalSorted @($persistence | ForEach-Object { $_.kind })
$pe = if ($kinds.Count -eq 0) { 'PERSISTENCE=none' } else { $kinds[0] }
$pr = if ($kinds.Count -eq 0) { 'The answer says the app saves nothing: data lives in memory only.' } else { "The answer names these kinds of storage: $($kinds -join ', ')." }
Add-Stimulus 'persistence' 'Does the app save its data anywhere? If so, where?' "PERSISTENCE=none, or PERSISTENCE=<kinds, comma-separated: $($PersistencePatterns.Keys -join ', ')>" $pe $pr
$windows = Get-OrdinalSorted @($views | Where-Object { $_.kind -eq 'Window' -and $_.name -ne $startupView } | ForEach-Object { $_.name })
if ($windows.Count -gt 0) {
    $all = Get-OrdinalSorted @($views | Where-Object { $_.kind -eq 'Window' } | ForEach-Object { $_.name })
    Add-Stimulus 'windows' 'Which windows (Window classes) does the app define?' 'WINDOWS=<class names, comma-separated>' $windows[0] "The answer names these windows and no others: $($all -join ', ')."
}

$y = [System.Collections.Generic.List[string]]::new()
$y.Add('name: system-md-from-inventory')
$y.Add('description: >')
$y.Add("  Checks whether docs/system.md alone lets an agent answer questions about $appName. The expected")
$y.Add('  answers come from docs/wpf-inventory.json, which New-WpfSystemMd.ps1 extracted from the code.')
$y.Add('version: "1.0"')
$y.Add('type: capability')
$y.Add('')
$y.Add('agent_environment:')
$y.Add('  files:')
$y.Add('    - src: ../../docs/system.md')
$y.Add('      dest: system.md')
$y.Add('')
$y.Add('defaults:')
$y.Add('  runs: 1')
$y.Add('  timeout: 3m')
$y.Add('')
$y.Add('stimuli:')
foreach ($s in $stimuli) {
    $y.Add("  - name: $($s.name)")
    $y.Add('    prompt: |')
    $y.Add('      Answer ONLY from the file system.md in your workspace. Do not create or modify files.')
    $y.Add("      $($s.question)")
    $y.Add("      End your reply with one line in the form: $($s.ending)")
    $y.Add('    rubric:')
    $y.Add("      - $(ConvertTo-YamlString $s.rubric)")
    $y.Add('    graders:')
    $y.Add('      - type: output-contains')
    $y.Add("        name: $($s.name)-fact")
    $y.Add('        config:')
    $y.Add("          substring: $(ConvertTo-YamlString $s.expect)")
    $y.Add('      - type: prompt')
    $y.Add("        name: judge-$($s.name)")
    $y.Add('        config:')
    $y.Add('          scoring: binary')
    $y.Add('')
}
$evalYaml = ($y -join "`n").TrimEnd("`n") + "`n"

# ---------------------------------------------------------------------------------------------------------------
# Write
# ---------------------------------------------------------------------------------------------------------------

$outputs = [ordered]@{
    (Join-Path $OutDir 'docs/wpf-inventory.json') = $json.TrimEnd("`n") + "`n"
    (Join-Path $OutDir 'docs/system.md')          = $systemMd
    (Join-Path $OutDir 'docs/system-md-fill.md')  = $fillMd
}
if ($Eval) { $outputs[(Join-Path $OutDir 'evals/system-md/eval.yaml')] = $evalYaml }

$existing = @($outputs.Keys | Where-Object { Test-Path -LiteralPath $_ })
if ($existing.Count -gt 0 -and -not $Force) {
    [Console]::Error.WriteLine('Refusing to overwrite (use -Force):')
    foreach ($e in $existing) { [Console]::Error.WriteLine("  $e") }
    exit 1
}

$utf8 = [Text.UTF8Encoding]::new($false)
foreach ($k in $outputs.Keys) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $k))
    [IO.File]::WriteAllText($k, $outputs[$k], $utf8)
    Write-Host "Wrote $k"
}
$holes = ([regex]::Matches($systemMd, 'FILL:')).Count
Write-Host "Views: $($views.Count); edges: $($navigation.Count); commands: $($commands.Count); rules: $($validationRules.Count); data providers: $($dataProviders.Count); gap hints: $($gapHints.Count); FILL holes: $holes"
if ($parseErrors.Count -gt 0) { Write-Warning "$($parseErrors.Count) XAML files could not be parsed; see parseErrors in the inventory." }
exit 0
