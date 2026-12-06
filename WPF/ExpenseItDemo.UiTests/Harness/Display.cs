using System;
using System.Drawing;
using System.Runtime.InteropServices;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>Monitor facts in physical pixels (the test process is DPI-aware, see <see cref="DpiAwareness" />).</summary>
    public static class Display
    {
        /// <summary>The work area (screen minus taskbar) of the monitor that holds the window.</summary>
        public static Rectangle WorkArea(IntPtr hwnd)
        {
            var info = new MonitorInfo { Size = Marshal.SizeOf<MonitorInfo>() };
            GetMonitorInfo(MonitorFromWindow(hwnd, 2 /* MONITOR_DEFAULTTONEAREST */), ref info);
            return Rectangle.FromLTRB(info.Work.Left, info.Work.Top, info.Work.Right, info.Work.Bottom);
        }

        /// <summary>Physical pixels per device-independent pixel for the window, for example 1.5 at 150 %.</summary>
        public static double Scale(IntPtr hwnd) => GetDpiForWindow(hwnd) / 96.0;

        [StructLayout(LayoutKind.Sequential)]
        private struct Rect
        {
            public int Left, Top, Right, Bottom;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct MonitorInfo
        {
            public int Size;
            public Rect Monitor;
            public Rect Work;
            public uint Flags;
        }

        [DllImport("user32.dll")]
        private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);

        [DllImport("user32.dll")]
        private static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);

        [DllImport("user32.dll")]
        private static extern uint GetDpiForWindow(IntPtr hwnd);
    }
}
