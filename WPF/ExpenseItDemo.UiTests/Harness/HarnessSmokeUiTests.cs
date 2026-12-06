using System.Diagnostics;
using System.IO;
using Xunit;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     Checks the harness itself. The names are not spec scenarios, so the coverage check ignores this folder and
    ///     the orderer runs them first.
    /// </summary>
    [Collection(UiCollection.Name)]
    public class HarnessSmokeUiTests
    {
        [Fact(DisplayName = "Harness: launch, screenshot and close")]
        public void LaunchScreenshotAndClose()
        {
            int pid = 0;
            Ui.Run(app =>
            {
                pid = app.ProcessId;
                Assert.Equal("ExpenseIt Standalone", app.Main.Title);
                app.Shot("main window");
            });

            Assert.False(IsRunning(pid), "ExpenseIt9.exe is still running after the scenario.");
            Assert.True(File.Exists(Path.Combine(Evidence.Directory,
                Evidence.Slug("Harness: launch, screenshot and close") + "--01-main-window.png")));
        }

        private static bool IsRunning(int pid)
        {
            try
            {
                return !Process.GetProcessById(pid).HasExited;
            }
            catch (System.ArgumentException)
            {
                return false;
            }
        }
    }
}
