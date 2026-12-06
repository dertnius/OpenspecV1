using System.Text.RegularExpressions;
using Microsoft.Playwright;

namespace ExpenseIt.Web.Tests.Harness;

/// <summary>
///     Saves a viewport screenshot (a full-page capture resizes the page and hides hover tooltips) per e2e test as evidence of a migrated scenario. The folder is
///     <c>EVIDENCE_DIR</c> when set, relative to the repo root (for example <c>re-write/evidence/&lt;change&gt;</c>), otherwise
///     <c>evidence/</c> next to the test assembly.
/// </summary>
public static class Evidence
{
    public static string Directory
    {
        get
        {
            var dir = Environment.GetEnvironmentVariable("EVIDENCE_DIR");
            // A relative EVIDENCE_DIR is relative to the repo root, not to the test host's working folder.
            return string.IsNullOrWhiteSpace(dir) ? Path.Combine(AppContext.BaseDirectory, "evidence") : Path.GetFullPath(dir, RepoPaths.Root);
        }
    }

    /// <summary>Saves <c>&lt;capability&gt;--&lt;scenario&gt;.png</c>, named after the test's DisplayName.</summary>
    public static async Task<string> ScreenshotAsync(IPage page, string displayName)
    {
        System.IO.Directory.CreateDirectory(Directory);
        var file = Regex.Replace(displayName.Replace(" / ", "--"), @"[^A-Za-z0-9\-]+", "-").Trim('-').ToLowerInvariant();
        var path = Path.Combine(Directory, file + ".png");
        await page.ScreenshotAsync(new PageScreenshotOptions { Path = path, FullPage = false, Animations = ScreenshotAnimations.Disabled });
        return path;
    }
}
