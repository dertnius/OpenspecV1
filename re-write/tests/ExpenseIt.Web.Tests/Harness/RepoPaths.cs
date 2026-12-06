namespace ExpenseIt.Web.Tests.Harness;

/// <summary>Finds the repository folders by walking up from the test assembly.</summary>
public static class RepoPaths
{
    /// <summary>The repository root: the folder that holds both <c>WPF/openspec/specs</c> and <c>re-write</c>.</summary>
    public static string Root { get; } = FindRoot();

    public static string ReWrite => Path.Combine(Root, "re-write");

    public static string OpenSpec => Path.Combine(Root, "WPF", "openspec");

    private static string FindRoot()
    {
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir != null; dir = dir.Parent)
        {
            if (Directory.Exists(Path.Combine(dir.FullName, "WPF", "openspec", "specs"))
                && Directory.Exists(Path.Combine(dir.FullName, "re-write")))
            {
                return dir.FullName;
            }
        }

        throw new DirectoryNotFoundException($"No folder with WPF/openspec/specs and re-write above {AppContext.BaseDirectory}.");
    }
}
