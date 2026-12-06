using System;
using System.IO;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>Finds the WPF folder (the one holding <c>openspec/specs</c>) and the repo root above it.</summary>
    public static class RepoPaths
    {
        private static readonly Lazy<string> Wpf = new Lazy<string>(FindWpfRoot);

        public static string WpfRoot => Wpf.Value;

        public static string Root => Path.GetDirectoryName(WpfRoot);

        /// <summary>The app under test, built next to the test assembly through the project reference.</summary>
        public static string AppExe => Path.Combine(AppContext.BaseDirectory, "ExpenseIt9.exe");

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
    }
}
