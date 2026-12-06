using System;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     UI Automation reports bounds in physical pixels. The test host is not DPI-aware, so on a scaled display
    ///     (for example 150 %) its screen captures would use logical pixels and miss the app's windows. Making the
    ///     process per-monitor DPI-aware before anything else runs lines the two up.
    /// </summary>
    internal static class DpiAwareness
    {
        private static readonly IntPtr PerMonitorAwareV2 = new IntPtr(-4);

        [ModuleInitializer]
        internal static void Enable()
        {
            // Fails harmlessly when the awareness is already set (for example by the host's manifest).
            SetProcessDpiAwarenessContext(PerMonitorAwareV2);
        }

        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    }
}
