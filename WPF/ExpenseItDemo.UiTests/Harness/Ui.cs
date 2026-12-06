using System;
using System.Diagnostics;
using System.Reflection;
using System.Runtime.CompilerServices;
using Xunit;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     Runs one scenario against a fresh app: starts the evidence entry, launches <c>ExpenseIt9.exe</c>, runs the
    ///     body, saves a "failure" screenshot if it throws, and always closes the app.
    ///     The scenario name is the calling test's <c>[Fact(DisplayName = ...)]</c>, so it is written only once.
    /// </summary>
    public static class Ui
    {
        [MethodImpl(MethodImplOptions.NoInlining)]
        public static void Run(Action<AppSession> body)
        {
            // Frame 1 is the test method itself: xUnit calls it through reflection, so nothing inlines it away.
            var test = new StackFrame(1).GetMethod();
            var name = test?.GetCustomAttribute<FactAttribute>()?.DisplayName
                       ?? throw new InvalidOperationException("Ui.Run must be called directly from a [Fact] with a DisplayName.");

            UiRun.Caption = name;
            Evidence.BeginScenario(name, UiRun.VideoTime?.TotalSeconds);
            using var session = new AppSession(name);
            try
            {
                body(session);
            }
            catch
            {
                try
                {
                    session.Shot("failure");
                }
                catch
                {
                    // The screenshot is a bonus; the original failure is what matters.
                }

                throw;
            }
        }
    }
}
