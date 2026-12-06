using System;
using System.Runtime.InteropServices;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     Puts a window in front and gives it keyboard focus even while another app (a terminal, an editor) is in
    ///     the foreground. Windows refuses a plain SetForegroundWindow from a background process (foreground lock), so
    ///     this briefly makes the window topmost (it shows on top) and attaches to the foreground thread's input (it
    ///     gets focus).
    /// </summary>
    internal static class Foreground
    {
        private static readonly IntPtr HwndTopmost = new IntPtr(-1);
        private static readonly IntPtr HwndNoTopmost = new IntPtr(-2);
        private const uint NoMoveNoSizeShow = 0x0002 | 0x0001 | 0x0040; // SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW

        public static void Bring(IntPtr hwnd)
        {
            if (hwnd == IntPtr.Zero)
            {
                return;
            }

            SetWindowPos(hwnd, HwndTopmost, 0, 0, 0, 0, NoMoveNoSizeShow);
            SetWindowPos(hwnd, HwndNoTopmost, 0, 0, 0, 0, NoMoveNoSizeShow);

            var foregroundThread = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero);
            var ownThread = GetCurrentThreadId();
            var attached = foregroundThread != ownThread && AttachThreadInput(ownThread, foregroundThread, true);
            try
            {
                BringWindowToTop(hwnd);
                SetForegroundWindow(hwnd);
            }
            finally
            {
                if (attached)
                {
                    AttachThreadInput(ownThread, foregroundThread, false);
                }
            }
        }

        public static bool IsForeground(IntPtr hwnd) => GetForegroundWindow() == hwnd;

        /// <summary>
        ///     Whether the window takes mouse and keyboard input. A modal dialog (ShowDialog) disables its owner this
        ///     way; WPF's own IsEnabled, which UI Automation reports, does not change.
        /// </summary>
        public static bool AcceptsInput(IntPtr hwnd) => IsWindowEnabled(hwnd);

        [DllImport("user32.dll")]
        private static extern bool IsWindowEnabled(IntPtr hwnd);

        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int cx, int cy, uint flags);

        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hwnd, IntPtr processId);

        [DllImport("kernel32.dll")]
        private static extern uint GetCurrentThreadId();

        [DllImport("user32.dll")]
        private static extern bool AttachThreadInput(uint attach, uint attachTo, bool doAttach);

        [DllImport("user32.dll")]
        private static extern bool BringWindowToTop(IntPtr hwnd);

        [DllImport("user32.dll")]
        private static extern bool SetForegroundWindow(IntPtr hwnd);
    }
}
