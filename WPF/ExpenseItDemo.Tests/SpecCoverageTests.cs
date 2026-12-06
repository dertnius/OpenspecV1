using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using Xunit;
using Xunit.Abstractions;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     Keeps the specs, the tests and scenario-coverage.md in step, and writes
    ///     scenario-coverage-report.md next to the test assembly.
    ///     Every "#### Scenario:" in openspec/specs must be either automated (a [Fact] whose DisplayName is
    ///     "capability / Scenario heading") or listed as manual in scenario-coverage.md, never both and never neither.
    /// </summary>
    public class SpecCoverageTests
    {
        private static readonly Regex ScenarioHeading = new Regex(@"^#### Scenario:\s*(.+?)\s*$", RegexOptions.Multiline);
        private static readonly Regex RequirementHeading = new Regex(@"^### Requirement:\s*(.+?)\s*$");

        private readonly ITestOutputHelper _output;

        public SpecCoverageTests(ITestOutputHelper output)
        {
            _output = output;
        }

        [Fact]
        public void Every_spec_scenario_is_automated_or_marked_manual()
        {
            var wpfRoot = FindWpfRoot();
            // Main specs plus the spec deltas of open (not archived) changes, so a scenario a change adds can be
            // tested before the change is archived. Scenarios of requirements that an open change REMOVES are dropped,
            // so their tests can go in the same change.
            var removed = RemovedRequirements(OpenChangeSpecDirs(wpfRoot));
            var scenarios = ReadSpecScenarios(Path.Combine(wpfRoot, "openspec", "specs"), removed)
                .Concat(OpenChangeSpecDirs(wpfRoot).SelectMany(d => ReadSpecScenarios(d, removed)))
                .Distinct(StringComparer.Ordinal)
                .ToList();
            var automated = AutomatedScenarios();
            var matrix = ReadMatrix(Path.Combine(wpfRoot, "ExpenseItDemo.Tests", "scenario-coverage.md"));

            var problems = new List<string>();
            foreach (var scenario in scenarios)
            {
                var hasTest = automated.ContainsKey(scenario);
                matrix.TryGetValue(scenario, out var row);
                if (row == null)
                {
                    problems.Add($"Not in scenario-coverage.md: {scenario}");
                }
                else if (row.WebOnly)
                {
                    if (hasTest)
                    {
                        problems.Add($"Marked web-only but has a WPF test: {scenario}");
                    }
                    else if (string.IsNullOrWhiteSpace(row.Reason))
                    {
                        problems.Add($"Web-only without a reason: {scenario}");
                    }
                }
                else if (row.Manual && hasTest)
                {
                    problems.Add($"Marked manual but has a test: {scenario}");
                }
                else if (!row.Manual && !hasTest)
                {
                    problems.Add($"Marked automated but no test has this DisplayName: {scenario}");
                }
                else if (row.Manual && string.IsNullOrWhiteSpace(row.Reason))
                {
                    problems.Add($"Manual without a reason: {scenario}");
                }
                else if (!row.Manual && row.Layer != automated[scenario])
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
            var model = scenarios.Count(s => automated.TryGetValue(s, out var l) && HasLayer(l, "model"));
            var window = scenarios.Count(s => automated.TryGetValue(s, out var l) && HasLayer(l, "window"));
            var ui = scenarios.Count(s => automated.TryGetValue(s, out var l) && HasLayer(l, "ui"));
            var total = scenarios.Count(automated.ContainsKey);
            var manual = scenarios.Count(s => matrix.TryGetValue(s, out var r) && r.Manual);
            var webOnly = scenarios.Count(s => matrix.TryGetValue(s, out var r) && r.WebOnly);
            var gaps = GapScenarios();

            var sb = new StringBuilder();
            sb.AppendLine("# Scenario coverage report");
            sb.AppendLine();
            sb.AppendLine($"Scenarios: {scenarios.Count}. Automated: {total} ({model} model, {window} window, {ui} ui; a scenario can have several layers). Manual: {manual}. Web only: {webOnly}. Pinned gaps: {gaps.Count}.");
            sb.AppendLine();
            sb.AppendLine("| Capability | Automated | Manual | Total |");
            sb.AppendLine("|---|---|---|---|");
            foreach (var group in scenarios.GroupBy(s => s.Split(" / ")[0]))
            {
                var a = group.Count(automated.ContainsKey);
                sb.AppendLine($"| {group.Key} | {a} | {group.Count() - a} | {group.Count()} |");
            }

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
            _output.WriteLine($"Automated {total}/{scenarios.Count} ({model} model, {window} window, {ui} ui), manual {manual}. Report: {path}");
        }

        private static string FindWpfRoot()
        {
            for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir != null; dir = dir.Parent)
            {
                if (Directory.Exists(Path.Combine(dir.FullName, "openspec", "specs")))
                {
                    return dir.FullName;
                }
            }

            throw new DirectoryNotFoundException($"No openspec/specs folder above {AppContext.BaseDirectory}.");
        }

        private static IEnumerable<string> OpenChangeSpecDirs(string wpfRoot)
        {
            var changes = Path.Combine(wpfRoot, "openspec", "changes");
            if (!Directory.Exists(changes))
            {
                return Enumerable.Empty<string>();
            }

            return Directory.GetDirectories(changes)
                .Where(d => Path.GetFileName(d) != "archive")
                .Select(d => Path.Combine(d, "specs"))
                .Where(Directory.Exists);
        }

        /// <summary>
        ///     Collects "capability / Scenario" for every scenario, skipping those under a requirement in
        ///     <paramref name="removed" /> ("capability / Requirement").
        /// </summary>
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

        /// <summary>
        ///     DisplayName → its layers in canonical order, for example "window" or "window, ui": the Layer trait of the
        ///     tests in this assembly, plus "ui" for each test of the UI test project (<see cref="UiTests" />).
        /// </summary>
        private static Dictionary<string, string> AutomatedScenarios()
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

            var uiNames = new HashSet<string>(StringComparer.Ordinal);
            foreach (var (name, _) in UiTests())
            {
                if (!uiNames.Add(name))
                {
                    throw new InvalidOperationException($"Two UI tests share the DisplayName '{name}'.");
                }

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
                .Concat(UiTests().Where(t => t.Gap).Select(t => t.Name))
                .ToHashSet(StringComparer.Ordinal);
        }

        private static readonly Regex UiFact = new Regex(
            @"\[(?:Xunit\.)?Fact\(DisplayName\s*=\s*""(?<name>[^""]+)""\)\](?<attrs>(?:\s*\[[^\]]*\])*)", RegexOptions.Compiled);

        /// <summary>
        ///     The UI tests in <c>WPF/ExpenseItDemo.UiTests</c> (layer "ui"), read from source so this headless project
        ///     needs no reference to FlaUI. <c>Harness/</c> is skipped: its smoke tests name no scenario.
        /// </summary>
        private static IEnumerable<(string Name, bool Gap)> UiTests()
        {
            var dir = Path.Combine(FindWpfRoot(), "ExpenseItDemo.UiTests");
            if (!Directory.Exists(dir))
            {
                return Enumerable.Empty<(string, bool)>();
            }

            var harness = Path.Combine(dir, "Harness") + Path.DirectorySeparatorChar;
            var build = new[] { Path.Combine(dir, "bin") + Path.DirectorySeparatorChar, Path.Combine(dir, "obj") + Path.DirectorySeparatorChar };
            return Directory.GetFiles(dir, "*.cs", SearchOption.AllDirectories)
                .Where(f => !f.StartsWith(harness, StringComparison.OrdinalIgnoreCase) && !build.Any(b => f.StartsWith(b, StringComparison.OrdinalIgnoreCase)))
                .SelectMany(f => UiFact.Matches(File.ReadAllText(f)))
                .Select(m => (m.Groups["name"].Value,
                    Regex.IsMatch(m.Groups["attrs"].Value, @"Trait\(\s*""Gap""\s*,\s*""true""\s*\)")))
                .ToList();
        }

        private static readonly string[] LayerOrder = { "model", "window", "ui" };

        /// <summary>"ui, window" and "window, ui" both become "window, ui"; unknown layers sort last.</summary>
        private static string CanonicalLayers(IEnumerable<string> layers)
        {
            return string.Join(", ", layers.Select(l => l.Trim()).Where(l => l.Length > 0).Distinct()
                .OrderBy(l => Array.IndexOf(LayerOrder, l) is var i && i >= 0 ? i : LayerOrder.Length)
                .ThenBy(l => l, StringComparer.Ordinal));
        }

        private static bool HasLayer(string layers, string layer) => layers.Split(", ").Contains(layer);

        private static IEnumerable<(string Name, string Value)> Traits(MethodInfo method)
        {
            return method.GetCustomAttributesData()
                .Concat(method.DeclaringType!.GetCustomAttributesData())
                .Where(a => a.AttributeType == typeof(TraitAttribute))
                .Select(a => ((string)a.ConstructorArguments[0].Value, (string)a.ConstructorArguments[1].Value));
        }

        /// <summary>
        ///     Reads rows "| capability | Scenario | automated: model | |", "| capability | Scenario | manual | reason |"
        ///     or "| capability | Scenario | web-only | reason |". A web-only scenario describes only the Blazor app and is
        ///     tested in re-write/; it needs a reason and no WPF test.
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

        private sealed record MatrixRow(bool Manual, string Layer, string Reason, bool WebOnly = false);
    }
}
