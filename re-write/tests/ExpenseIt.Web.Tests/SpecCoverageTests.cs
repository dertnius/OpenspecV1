using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using ExpenseIt.Web.Tests.Harness;
using Xunit;
using Xunit.Abstractions;

namespace ExpenseIt.Web.Tests;

/// <summary>
///     The web app's coverage gate, the counterpart of the WPF <c>SpecCoverageTests</c>. It checks only migrated
///     capabilities: those with at least one row in <c>re-write/scenario-coverage.md</c>. Every scenario of a migrated
///     capability, in the main specs or in an open change's delta, and not under a requirement an open change
///     removes, needs exactly one row:
///     <c>automated: unit|e2e</c> (a [Fact] with DisplayName "capability / Scenario" and that Layer trait exists),
///     <c>manual</c> or <c>wpf-only</c> (both with a reason). Writes <c>scenario-coverage-report.md</c> next to the
///     test assembly, and into <c>EVIDENCE_DIR</c> when it is set.
/// </summary>
public sealed class SpecCoverageTests(ITestOutputHelper output)
{
    private static readonly Regex ScenarioHeading = new(@"^#### Scenario:\s*(.+?)\s*$");
    private static readonly Regex RequirementHeading = new(@"^### Requirement:\s*(.+?)\s*$");
    private static readonly string[] Layers = { "unit", "e2e" };

    [Fact]
    public void Every_migrated_scenario_is_automated_manual_or_wpf_only()
    {
        var matrix = ReadMatrix(Path.Combine(RepoPaths.ReWrite, "scenario-coverage.md"));
        var migrated = matrix.Keys.Select(k => k.Split(" / ")[0]).ToHashSet(StringComparer.Ordinal);
        // Scenarios of requirements that an open change REMOVES are dropped, like in the WPF gate, so their tests and
        // rows can go in the same change.
        var removed = RemovedRequirements(OpenChangeSpecDirs());
        var scenarios = ReadSpecScenarios(Path.Combine(RepoPaths.OpenSpec, "specs"), removed)
            .Concat(OpenChangeSpecDirs().SelectMany(d => ReadSpecScenarios(d, removed)))
            .Where(s => migrated.Contains(s.Split(" / ")[0]))
            .Distinct(StringComparer.Ordinal)
            .ToList();
        var automated = AutomatedScenarios();

        var problems = new List<string>();
        foreach (var scenario in scenarios)
        {
            var hasTest = automated.TryGetValue(scenario, out var layer);
            if (!matrix.TryGetValue(scenario, out var row))
            {
                problems.Add($"Not in re-write/scenario-coverage.md: {scenario}");
            }
            else if (row.Status == "automated")
            {
                if (!hasTest)
                {
                    problems.Add($"Marked automated but no test has this DisplayName: {scenario}");
                }
                else if (row.Layer != layer)
                {
                    problems.Add($"Layer is '{row.Layer}' in the matrix but '{layer}' on the test: {scenario}");
                }
            }
            else if (hasTest)
            {
                problems.Add($"Marked {row.Status} but has a test: {scenario}");
            }
            else if (string.IsNullOrWhiteSpace(row.Reason))
            {
                problems.Add($"{row.Status} without a reason: {scenario}");
            }
        }

        problems.AddRange(automated.Keys.Except(scenarios).Select(s => $"Test names no migrated spec scenario: {s}"));
        problems.AddRange(matrix.Keys.Except(scenarios).Select(s => $"Matrix row names no spec scenario: {s}"));

        WriteReport(scenarios, automated, matrix);

        Assert.True(problems.Count == 0,
            $"{problems.Count} coverage problem(s):{Environment.NewLine}" + string.Join(Environment.NewLine, problems));
    }

    private void WriteReport(List<string> scenarios, Dictionary<string, string> automated, Dictionary<string, MatrixRow> matrix)
    {
        string Status(string s) => matrix.TryGetValue(s, out var r) ? r.Status : "uncovered";

        var sb = new StringBuilder();
        sb.AppendLine("# Web scenario coverage report");
        sb.AppendLine();
        sb.AppendLine($"Migrated scenarios: {scenarios.Count}. " +
                      $"Automated: {scenarios.Count(automated.ContainsKey)} " +
                      $"({scenarios.Count(s => automated.GetValueOrDefault(s) == "unit")} unit, {scenarios.Count(s => automated.GetValueOrDefault(s) == "e2e")} e2e). " +
                      $"Manual: {scenarios.Count(s => Status(s) == "manual")}. WPF only: {scenarios.Count(s => Status(s) == "wpf-only")}.");
        sb.AppendLine();
        sb.AppendLine("| Capability | Automated | Manual | WPF only | Total |");
        sb.AppendLine("|---|---|---|---|---|");
        foreach (var group in scenarios.GroupBy(s => s.Split(" / ")[0]))
        {
            sb.AppendLine($"| {group.Key} | {group.Count(automated.ContainsKey)} | {group.Count(s => Status(s) == "manual")} | {group.Count(s => Status(s) == "wpf-only")} | {group.Count()} |");
        }

        sb.AppendLine();
        sb.AppendLine("| Scenario | Status |");
        sb.AppendLine("|---|---|");
        foreach (var s in scenarios)
        {
            var status = automated.TryGetValue(s, out var layer)
                ? $"automated: {layer}"
                : matrix.TryGetValue(s, out var row) ? $"{row.Status}: {row.Reason}" : "**uncovered**";
            sb.AppendLine($"| {s} | {status} |");
        }

        var path = Path.Combine(AppContext.BaseDirectory, "scenario-coverage-report.md");
        File.WriteAllText(path, sb.ToString());
        if (!string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable("EVIDENCE_DIR")))
        {
            Directory.CreateDirectory(Evidence.Directory);
            File.WriteAllText(Path.Combine(Evidence.Directory, "scenario-coverage-report.md"), sb.ToString());
        }

        output.WriteLine($"Migrated scenarios {scenarios.Count}, automated {scenarios.Count(automated.ContainsKey)}. Report: {path}");
    }

    private static IEnumerable<string> OpenChangeSpecDirs()
    {
        var changes = Path.Combine(RepoPaths.OpenSpec, "changes");
        return Directory.Exists(changes)
            ? Directory.GetDirectories(changes)
                .Where(d => Path.GetFileName(d) != "archive")
                .Select(d => Path.Combine(d, "specs"))
                .Where(Directory.Exists)
            : Enumerable.Empty<string>();
    }

    /// <summary>
    ///     "capability / Scenario" for every scenario, skipping those under a requirement in <paramref name="removed" />
    ///     ("capability / Requirement").
    /// </summary>
    private static List<string> ReadSpecScenarios(string specsDir, HashSet<string> removed) =>
        Directory.GetDirectories(specsDir)
            .Where(d => File.Exists(Path.Combine(d, "spec.md")))
            .OrderBy(d => d, StringComparer.Ordinal)
            .SelectMany(dir =>
            {
                var capability = Path.GetFileName(dir);
                var result = new List<string>();
                string? requirement = null;
                foreach (var line in File.ReadLines(Path.Combine(dir, "spec.md")))
                {
                    if (RequirementHeading.Match(line) is { Success: true } req)
                    {
                        requirement = req.Groups[1].Value;
                    }
                    else if (ScenarioHeading.Match(line) is { Success: true } scenario
                             && !removed.Contains($"{capability} / {requirement}"))
                    {
                        result.Add($"{capability} / {scenario.Groups[1].Value}");
                    }
                }

                return result;
            })
            .ToList();

    /// <summary>"capability / Requirement" for each requirement under "## REMOVED Requirements" in an open change.</summary>
    private static HashSet<string> RemovedRequirements(IEnumerable<string> changeSpecDirs)
    {
        var removed = new HashSet<string>(StringComparer.Ordinal);
        foreach (var specFile in changeSpecDirs.SelectMany(d => Directory.GetFiles(d, "spec.md", SearchOption.AllDirectories)))
        {
            var capability = Path.GetFileName(Path.GetDirectoryName(specFile))!;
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

    /// <summary>DisplayName → Layer trait.</summary>
    private static Dictionary<string, string> AutomatedScenarios()
    {
        var result = new Dictionary<string, string>(StringComparer.Ordinal);
        var methods = typeof(SpecCoverageTests).Assembly.GetTypes()
            .SelectMany(t => t.GetMethods(BindingFlags.Instance | BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic))
            .Where(m => m.GetCustomAttribute<FactAttribute>() is { DisplayName: not null });
        foreach (var method in methods)
        {
            var name = method.GetCustomAttribute<FactAttribute>()!.DisplayName!;
            var layer = method.GetCustomAttributesData()
                .Concat(method.DeclaringType!.GetCustomAttributesData())
                .Where(a => a.AttributeType == typeof(TraitAttribute) && (string?)a.ConstructorArguments[0].Value == "Layer")
                .Select(a => (string?)a.ConstructorArguments[1].Value)
                .FirstOrDefault() ?? "(no Layer trait)";
            if (!result.TryAdd(name, layer))
            {
                throw new InvalidOperationException($"Two tests share the DisplayName '{name}'.");
            }
        }

        return result;
    }

    /// <summary>Reads rows "| capability | Scenario | automated: e2e | |", "| ... | manual | reason |" or "| ... | wpf-only | reason |".</summary>
    private static Dictionary<string, MatrixRow> ReadMatrix(string path)
    {
        var rows = new Dictionary<string, MatrixRow>(StringComparer.Ordinal);
        foreach (var line in File.ReadLines(path))
        {
            var cells = line.Split('|').Select(c => c.Trim()).ToArray();
            if (cells.Length < 6)
            {
                continue;
            }

            MatrixRow row;
            if (cells[3].StartsWith("automated", StringComparison.Ordinal))
            {
                var layer = cells[3]["automated".Length..].TrimStart(':', ' ');
                if (!Layers.Contains(layer))
                {
                    throw new InvalidOperationException($"Unknown layer '{layer}' in re-write/scenario-coverage.md: {cells[1]} / {cells[2]}");
                }

                row = new MatrixRow("automated", layer, cells[4]);
            }
            else if (cells[3] is "manual" or "wpf-only")
            {
                row = new MatrixRow(cells[3], null, cells[4]);
            }
            else
            {
                continue;
            }

            if (!rows.TryAdd($"{cells[1]} / {cells[2]}", row))
            {
                throw new InvalidOperationException($"Duplicate row in re-write/scenario-coverage.md: {cells[1]} / {cells[2]}");
            }
        }

        return rows;
    }

    private sealed record MatrixRow(string Status, string? Layer, string Reason);
}
