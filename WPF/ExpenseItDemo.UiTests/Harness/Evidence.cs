using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     Where a UI run puts its evidence, and the <c>manifest.json</c> that ties screenshots and video offsets to
    ///     scenarios. The folder is <c>EVIDENCE_DIR</c> when set, relative to the repo root, otherwise
    ///     <c>WPF/evidence/baseline</c>. A filtered run only replaces the entries of the scenarios it ran, so the
    ///     baseline of the other scenarios stays intact.
    /// </summary>
    public static class Evidence
    {
        private static readonly JsonSerializerOptions Json = new JsonSerializerOptions { WriteIndented = true };
        private static Manifest _manifest;

        /// <summary>Identifies this test run; the video of the run carries the same id.</summary>
        public static string RunId { get; } = DateTime.UtcNow.ToString("yyyyMMdd-HHmmss");

        public static string Directory
        {
            get
            {
                var dir = Environment.GetEnvironmentVariable("EVIDENCE_DIR");
                return string.IsNullOrWhiteSpace(dir)
                    ? Path.Combine(RepoPaths.WpfRoot, "evidence", "baseline")
                    : Path.GetFullPath(dir, RepoPaths.Root);
            }
        }

        public static string ManifestPath => Path.Combine(Directory, "manifest.json");

        /// <summary>"capability / Scenario" to "capability--scenario", the same rule as the Blazor evidence.</summary>
        public static string Slug(string displayName)
        {
            return Regex.Replace(displayName.Replace(" / ", "--"), @"[^A-Za-z0-9\-]+", "-").Trim('-').ToLowerInvariant();
        }

        /// <summary>Starts a scenario's entry and deletes the screenshots an earlier run left for it.</summary>
        public static void BeginScenario(string displayName, double? videoOffsetSeconds)
        {
            System.IO.Directory.CreateDirectory(Directory);
            foreach (var old in System.IO.Directory.GetFiles(Directory, Slug(displayName) + "--*.png"))
            {
                File.Delete(old);
            }

            var manifest = Load();
            manifest.Scenarios[displayName] = new ScenarioEntry
            {
                RunId = RunId,
                StartedUtc = DateTime.UtcNow,
                VideoOffsetSeconds = videoOffsetSeconds,
                Screenshots = new List<string>(),
            };
            Save();
        }

        /// <summary>Records a screenshot file (name only) for the scenario and returns its full path.</summary>
        public static string AddScreenshot(string displayName, string step)
        {
            var manifest = Load();
            var entry = manifest.Scenarios[displayName];
            var stepSlug = Regex.Replace(step, @"[^A-Za-z0-9\-]+", "-").Trim('-').ToLowerInvariant();
            var file = $"{Slug(displayName)}--{entry.Screenshots.Count + 1:00}-{stepSlug}.png";
            entry.Screenshots.Add(file);
            Save();
            return Path.Combine(Directory, file);
        }

        /// <summary>Records that this run's video exists (or doesn't), so the report only shows offsets that match it.</summary>
        public static void SetVideo(string file)
        {
            var manifest = Load();
            manifest.Video = file == null ? null : new VideoEntry { File = file, RunId = RunId };
            Save();
        }

        private static Manifest Load()
        {
            if (_manifest != null)
            {
                return _manifest;
            }

            _manifest = File.Exists(ManifestPath)
                ? JsonSerializer.Deserialize<Manifest>(File.ReadAllText(ManifestPath)) ?? new Manifest()
                : new Manifest();
            _manifest.Scenarios ??= new Dictionary<string, ScenarioEntry>();
            return _manifest;
        }

        private static void Save()
        {
            System.IO.Directory.CreateDirectory(Directory);
            // Sorted by name so the committed file only changes where a scenario changed.
            _manifest.Scenarios = _manifest.Scenarios.OrderBy(p => p.Key, StringComparer.Ordinal)
                .ToDictionary(p => p.Key, p => p.Value);
            File.WriteAllText(ManifestPath, JsonSerializer.Serialize(_manifest, Json));
        }

        public sealed class Manifest
        {
            public VideoEntry Video { get; set; }
            public Dictionary<string, ScenarioEntry> Scenarios { get; set; } = new Dictionary<string, ScenarioEntry>();
        }

        public sealed class VideoEntry
        {
            public string File { get; set; }
            public string RunId { get; set; }
        }

        public sealed class ScenarioEntry
        {
            public string RunId { get; set; }
            public DateTime StartedUtc { get; set; }
            public double? VideoOffsetSeconds { get; set; }
            public List<string> Screenshots { get; set; }
        }
    }
}
