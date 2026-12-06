# Design

## Context

See proposal.md - Why. Facts that shape the approach:

- `WPF/system.md` (185 lines) is the model for the output: naming convention, solution layout as an ASCII diagram,
  capability map, one section per capability, gaps, next steps. It is also the ground truth for checking the script
  against `-Path WPF`.
- `scripts/New-WpfMigrationAgentsMd.ps1` already discovers solutions, WPF projects (`UseWPF`), the target framework,
  test projects, views (XAML root `Window`/`UserControl`/`Page`) and the default branch. It ignores `bin/`, `obj/`,
  `.git/`, `node_modules/` and dot-folders, sorts with ordinal string order, and writes UTF-8 without BOM and with LF.
  Its generated `AGENTS.md` links `<docs/system.md>`.
- ExpenseIt shows the patterns the scan must catch: `StartupUri="MainWindow.xaml"` in `App.xaml`; `RoutedUICommand`
  with `InputGestures.Add(new KeyGesture(Key.C, ModifierKeys.Control | ModifierKeys.Shift))` in code;
  `var dlg = new CreateExpenseReportDialogBox {Owner = this}; dlg.ShowDialog();` (modal) and
  `new ViewChartWindow {Owner = this}; dlg.Show();` (modeless); two inline `XmlDataProvider`s; validation rules
  deriving from `ValidationRule`, one with an unanchored `Regex.IsMatch`; `_C` used twice in the dialog.
- The target repos are on GitLab. Their agents are Claude Code or GitHub Copilot CLI. vally is available here but
  may not be in a target repo.
- No known gap from `WPF/system.md` is carried or changed: no app behavior changes.

## Goals / Non-Goals

**Goals:**
- Facts are reproducible: the same repo gives the same `wpf-inventory.json` and the same skeleton bytes on Windows
  and Linux.
- Every fact in the skeleton can be traced to `file:line` in the inventory. Everything else is a visible hole.
- The fill step can be checked: the inventory is a checklist, and the eval asks questions whose answers come from it.

**Non-Goals:**
- A complete or correct `system.md` without the fill step.
- Parsing C# into a syntax tree. Regular expressions find the patterns above and miss others. A miss shows up as a
  hole, not as a wrong fact.
- Keeping `system.md` in sync with later code changes. The output is a starting point the team owns.

## Decisions

### 1. Three steps, one script

```
  pwsh New-WpfSystemMd.ps1 -Path <repo> [-Eval]
        |
        +--> docs/wpf-inventory.json     facts + evidence      (script, deterministic)
        +--> docs/system.md              skeleton + FILL holes (script, deterministic)
        +--> docs/system-md-fill.md      fill instructions     (script, static text)
        +--> evals/system-md/eval.yaml   with -Eval only       (script, from inventory)
                     |
                     v
  agent: "follow docs/system-md-fill.md"  --> docs/system.md filled, holes gone
                     |
                     v
  vally eval --eval-spec evals/system-md/eval.yaml   (optional, by the user)
```

- Alternative: script only (strategy A). Rejected in explore: it can't produce the behavior that made the vally eval
  pass.
- Alternative: agent only (strategy B). Rejected: it isn't reproducible and has no checklist to catch a missed window.
- Alternative: ship the fill step as a Claude Code skill. Rejected: target agents vary, and agent config files are out
  of scope (as in `add-wpf-migration-agents-md-generator`). A plain Markdown file works for any agent.

### 2. Discovery: XAML as XML, C# as text

| Fact | How | Evidence |
|---|---|---|
| Projects | `*.csproj`: WPF when it has `UseWPF`, or (legacy .NET Framework) the WPF project type GUID `60dc8134-...` or a `PresentationFramework` reference; `OutputType`, `AssemblyName`, TFM (`TargetFramework(s)` or `TargetFrameworkVersion`), `ProjectReference` | csproj path |
| Unused project hint | a referenced project whose root namespace and assembly name appear in no `using`, `xmlns` or type name of the app | csproj path |
| Startup | `App.xaml` `StartupUri`; otherwise the first view created (`new X`, `GetRequiredService<X>`) in the Application class, found by `: Application` or by the `x:Class` of `App.xaml` (code-behind often omits the base) | file:line |
| Views | XAML root `Window`/`UserControl`/`Page`: `x:Class`, `Title`, `Width`/`Height`/`MinWidth`/`MinHeight`, `WindowStartupLocation` | file |
| Navigation | in a `.cs` file, `new <View>` assigned to a variable, then `<var>.ShowDialog()` (modal) or `<var>.Show()` (modeless) in the same file; `Owner =` recorded. `Navigate(new X)` and `Frame Source` give `navigate`. Any other `new <View>` gives `created` (factories, window holders) | file:line of `new` |
| Commands | `new RoutedUICommand("<text>", "<name>", ...)`, `RoutedCommand`, built-ins in XAML (`ApplicationCommands.*`); `KeyGesture(Key.X, ModifierKeys...)` in code; `KeyBinding`/`InputGestureText` in XAML; rendered as `Ctrl+Shift+C` | file:line |
| Menus | `MenuItem` `Header` and `Command`, nested path (`File > Exit`) | file:line |
| Access keys | `_X` in `Content`, `Header`, `Text` of `Label`/`AccessText`; per view; duplicates flagged (case-insensitive) | file:line |
| Validation | classes deriving `ValidationRule`; their use under `Binding.ValidationRules` in XAML with the binding `Path` and rule properties | file:line |
| Data | `XmlDataProvider` (key, XPath, inline element count and the first 20 records' attributes), `ObjectDataProvider`, `x:Array` | file:line |
| Model | classes implementing `INotifyPropertyChanged`, deriving `ObservableCollection<T>`; `*ViewModel` classes | file:line |
| Persistence | `File.`, `StreamWriter`, `SqlConnection`, `DbContext`, `HttpClient`, `Settings.Default`, `IsolatedStorage`, `Registry.` | file:line; none found is a fact |
| Gap hints | duplicate access keys; unused projects; event handlers with an empty body; `Regex` in a validation rule whose pattern doesn't start with `^` and end with `$`; `TODO`/`HACK`/`FIXME` | file:line |

XAML files that fail to parse as XML are listed under `parseErrors` and skipped. The scan never stops on one file.
Line numbers in XAML come from `XDocument` parsed with `LoadOptions.SetLineInfo`.

The legacy-project rule, the `x:Class` startup rule and `created` edges were added during apply, after a test on
the public repo `File-New-Project/EarTrumpet` (a .NET Framework 4.6.2 WPF app without `UseWPF`) found no WPF project,
no startup and one edge out of seven views.

- Alternative: Roslyn. Rejected: a NuGet dependency ("ask first"), and it needs `dotnet`. The script stays one file.

### 3. The inventory is versioned JSON in stable order

`{ "schemaVersion": 1, "root": "<repo name>", "projects": [...], "startup": ..., "views": [...], "navigation": [...],
"commands": [...], "menus": [...], "accessKeys": [...], "validationRules": [...], "dataProviders": [...],
"modelClasses": [...], "persistence": [...], "gapHints": [...], "parseErrors": [...] }`.

Paths are relative with `/`. Arrays are sorted by ordinal file path, then line. No timestamps and no absolute paths,
so two runs give the same hash. The JSON is written with `ConvertTo-Json -Depth 10` and LF line endings.

### 4. The skeleton marks every hole the same way

- Facts are plain text. A hole is `<!-- FILL: <what>; sources: <file>, <file> -->` on its own line, so
  `Select-String 'FILL:'` counts the remaining work.
- Capability map: one candidate row per unit, IDs suggested in kebab-case from the unit, marked `(candidate)`:
  `application-shell` (startup window, menus, commands), one per non-startup view, `input-validation` if a
  `ValidationRule` exists, `ui-accessibility` if access keys or `AutomationProperties` exist, one per data provider
  only when it is used by more than one view. The fill step merges, renames or splits them.
- The solution layout diagram is plain ASCII: projects, then startup window and the navigation edges labeled
  `modal`/`modeless`/`navigate`/`created`, then data providers, model classes and validation rules. Lines wrap at
  `, ` so the box is at most 100 columns wide; non-ASCII characters become `?`.
- Gaps: each gap hint becomes a numbered "possible gap" with a FILL hole asking whether it is a real gap.

### 5. The fill instructions are rules, not prose

`docs/system-md-fill.md` tells the agent to: read `wpf-inventory.json` first; fill every hole, citing `file:line`;
not change lines without a hole; account for every inventory item in the capability map or say why it's dropped;
state seed data and shortcut outcomes exactly (the eval asks for them); keep gaps as gaps (describe, don't fix); move
anything it couldn't confirm from the code to "Unverified at runtime"; finish with `Select-String 'FILL:'` returning
nothing; use ASCII only in diagrams.

### 6. The eval is generated only from facts

With `-Eval`, up to six stimuli in the format of `WPF/evals/main-window/eval.yaml`, each with an `output-contains`
grader whose substring is an inventory value, plus a `prompt` grader with a one-line rubric:
startup window; the command a key gesture runs (first gesture found); which view a navigation edge opens and whether
it's modal (first modal edge); validation rule names; duplicate access keys (if any); persistence (none or the kinds
found). A stimulus whose fact is missing is left out. The eval is a check on the filled doc, not on the app.

### 7. Copy the discovery helpers instead of sharing them

The file walk, ordinal sort, path helpers and output writing are copied from `New-WpfMigrationAgentsMd.ps1`, with a
comment that names the source. Both scripts stay one file to copy into a repo.

- Alternative: a shared module. Rejected: it breaks the "one file" goal of the first script.

### 8. Output safety

Writes go only to `-OutDir`: `docs/wpf-inventory.json`, `docs/system.md`, `docs/system-md-fill.md`, and
`evals/system-md/eval.yaml` with `-Eval`. If any of them exists, the script exits 1 and writes nothing unless `-Force`.

## Risks / Trade-offs

- [Regex misses a pattern, for example navigation through a service or `Frame.Navigate`] -> The view still appears in
  the views list and the capability map. The fill step is told to account for every view, so a missing edge becomes a
  hole the agent fills from the code. `Frame.Navigate`/`NavigationService.Navigate` are matched as `navigate` edges.
- [MVVM apps: commands are `ICommand` properties on view models, not `RoutedUICommand`] -> `RelayCommand`/
  `DelegateCommand`/`ICommand` properties are listed as commands without gestures; their XAML `Command="{Binding X}"`
  usages are recorded.
- [Large repos: many views make a long skeleton] -> One row per view in the map. The per-capability sections hold only
  holes, so the length grows linearly. No cap: a cap would hide views.
- [Seed data may be personal data in a real repo] -> Only inline XAML data islands are read, and the fill
  instructions say to replace real names or emails with placeholders before committing.
- [The eval reuses inventory facts, so it can't catch a wrong fact the script produced] -> The self-test against
  `-Path WPF` (tasks) checks the script's facts against the hand-checked `WPF/system.md`.
- [Same model family fills and judges] -> The `output-contains` graders are exact and don't need a model.
