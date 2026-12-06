using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using Xunit.Abstractions;
using Xunit.Sdk;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     Runs the tests of a class in the order of the rows of <c>scenario-coverage.md</c>, which follows the specs,
    ///     so the video and the PDF read like the specs. Tests that name no row (harness smoke tests) run first.
    ///     As a test case orderer it sorts the tests inside a class; <see cref="SpecOrderFramework" /> uses
    ///     <see cref="Sort" /> on the whole run so the classes (capabilities) come in matrix order too.
    /// </summary>
    public class ScenarioOrderer : ITestCaseOrderer
    {
        private static readonly Regex Row = new Regex(@"^\|\s*([a-z0-9-]+)\s*\|\s*(.+?)\s*\|");
        private static readonly Lazy<Dictionary<string, int>> Positions = new Lazy<Dictionary<string, int>>(ReadPositions);

        public IEnumerable<TTestCase> OrderTestCases<TTestCase>(IEnumerable<TTestCase> testCases)
            where TTestCase : ITestCase
        {
            return Sort(testCases);
        }

        public static IEnumerable<TTestCase> Sort<TTestCase>(IEnumerable<TTestCase> testCases)
            where TTestCase : ITestCase
        {
            return testCases
                .OrderBy(tc => Positions.Value.TryGetValue(tc.DisplayName, out var p) ? p : -1)
                .ThenBy(tc => tc.DisplayName, StringComparer.Ordinal);
        }

        private static Dictionary<string, int> ReadPositions()
        {
            var matrix = Path.Combine(RepoPaths.WpfRoot, "ExpenseItDemo.Tests", "scenario-coverage.md");
            var positions = new Dictionary<string, int>(StringComparer.Ordinal);
            var index = 0;
            foreach (var line in File.ReadLines(matrix))
            {
                var m = Row.Match(line);
                if (m.Success && m.Groups[1].Value != "Capability")
                {
                    positions[$"{m.Groups[1].Value} / {m.Groups[2].Value}"] = index++;
                }
            }

            return positions;
        }
    }
}
