using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using FlaUI.Core;
using FlaUI.Core.AutomationElements;
using FlaUI.Core.Capturing;
using FlaUI.Core.Definitions;
using FlaUI.Core.Input;
using FlaUI.Core.Tools;
using FlaUI.Core.WindowsAPI;
using FlaUI.UIA3;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     One running <c>ExpenseIt9.exe</c>, started fresh for a scenario, plus the helpers the scenarios share:
    ///     finding windows and controls, real keyboard input, and screenshots of the app's own windows.
    /// </summary>
    public sealed class AppSession : IDisposable
    {
        public static readonly TimeSpan Timeout = TimeSpan.FromSeconds(10);

        private readonly string _scenario;
        private Application _app;

        public AppSession(string scenario)
        {
            _scenario = scenario;
            Automation = new UIA3Automation();
            Start();
        }

        public UIA3Automation Automation { get; }

        public Window Main { get; private set; }

        public int ProcessId => _app.ProcessId;

        public bool HasExited => _app.HasExited;

        /// <summary>Sets the step shown in the video caption.</summary>
        public void Step(string text)
        {
            UiRun.Caption = $"{_scenario}  -  {text}";
        }

        /// <summary>Lets the app finish input and rendering, then saves a screenshot of all its windows.</summary>
        public void Shot(string step)
        {
            Step(step);
            Settle();
            var bounds = AppWindows().Select(w => w.BoundingRectangle).Where(r => r.Width > 0 && r.Height > 0).ToList();
            if (bounds.Count == 0)
            {
                return;
            }

            var area = bounds.Aggregate(Rectangle.Union);
            area.Inflate(8, 8);
            using var image = Capture.Rectangle(area);
            image.ToFile(Evidence.AddScreenshot(_scenario, step));
        }

        /// <summary>Waits until the app is idle and gives WPF a moment to render.</summary>
        public void Settle()
        {
            if (!_app.HasExited)
            {
                _app.WaitWhileBusy(Timeout);
            }

            Wait.UntilInputIsProcessed(TimeSpan.FromMilliseconds(250));
        }

        /// <summary>The app's top-level windows (main, dialog, chart, MessageBox, menus and tooltips) and owned windows.</summary>
        public IReadOnlyList<AutomationElement> AppWindows()
        {
            if (_app.HasExited)
            {
                return Array.Empty<AutomationElement>();
            }

            var cf = Automation.ConditionFactory;
            var result = new List<AutomationElement>();
            var level = Automation.GetDesktop().FindAllChildren(cf.ByProcessId(_app.ProcessId)).ToList();
            // Owned windows nest: main window > dialog > chart window or MessageBox.
            for (var depth = 0; depth < 4 && level.Count > 0; depth++)
            {
                result.AddRange(level);
                level = level.SelectMany(w => w.FindAllChildren(cf.ByControlType(ControlType.Window))).ToList();
            }

            return result;
        }

        /// <summary>Waits for a window of the app with this title, top-level or owned by another window.</summary>
        public Window WaitForWindow(string title)
        {
            var found = Retry.WhileNull(
                () => AppWindows().FirstOrDefault(w => w.ControlType == ControlType.Window && w.Name == title),
                Timeout, TimeSpan.FromMilliseconds(100)).Result;
            if (found == null)
            {
                throw new InvalidOperationException($"No window titled '{title}' appeared within {Timeout.TotalSeconds} s.");
            }

            return found.AsWindow();
        }

        /// <summary>True while a window of the app with this title exists.</summary>
        public bool HasWindow(string title)
        {
            return AppWindows().Any(w => w.ControlType == ControlType.Window && w.Name == title);
        }

        /// <summary>Waits until no window of the app has this title.</summary>
        public bool WaitUntilClosed(string title)
        {
            return Retry.WhileTrue(() => HasWindow(title), Timeout, TimeSpan.FromMilliseconds(100)).Success;
        }

        /// <summary>Finds a control by AutomationId (the XAML x:Name), waiting for it to appear.</summary>
        public AutomationElement ById(AutomationElement root, string automationId)
        {
            return Require(root, cf => cf.ByAutomationId(automationId), $"AutomationId '{automationId}'");
        }

        /// <summary>Finds a control by its UIA name, waiting for it to appear.</summary>
        public AutomationElement ByName(AutomationElement root, string name, ControlType? type = null)
        {
            return Require(root,
                cf => type.HasValue ? cf.ByName(name).And(cf.ByControlType(type.Value)) : cf.ByName(name),
                $"name '{name}'");
        }

        private AutomationElement Require(AutomationElement root,
            Func<FlaUI.Core.Conditions.ConditionFactory, FlaUI.Core.Conditions.ConditionBase> condition, string what)
        {
            var element = Retry.WhileNull(() => root.FindFirstDescendant(condition(Automation.ConditionFactory)),
                Timeout, TimeSpan.FromMilliseconds(100)).Result;
            return element ?? throw new InvalidOperationException($"No element with {what} under '{root.Name}'.");
        }

        /// <summary>Brings a window to the foreground so real key presses reach it.</summary>
        public void Activate(Window window)
        {
            var hwnd = window.Properties.NativeWindowHandle.ValueOrDefault;
            Retry.WhileFalse(() =>
            {
                Foreground.Bring(hwnd);
                return Foreground.IsForeground(hwnd);
            }, Timeout, TimeSpan.FromMilliseconds(200));
            if (!Foreground.IsForeground(hwnd))
            {
                throw new InvalidOperationException(
                    $"'{window.Title}' could not be brought to the foreground. Keep the desktop free while the UI tests run.");
            }

            Settle();
        }

        /// <summary>Presses keys one after another (real input).</summary>
        public void Press(params VirtualKeyShort[] keys)
        {
            foreach (var key in keys)
            {
                Keyboard.Type(key);
            }

            Settle();
        }

        /// <summary>Presses a key combination such as Alt+F or Ctrl+Shift+C (real input).</summary>
        public void Chord(params VirtualKeyShort[] keys)
        {
            Keyboard.TypeSimultaneously(keys);
            Settle();
        }

        /// <summary>Types text into the focused control (real input).</summary>
        public void Type(string text)
        {
            Keyboard.Type(text);
            Settle();
        }

        /// <summary>Closes the app and starts it again: a new process with the seed data.</summary>
        public void Restart()
        {
            Stop();
            Start();
        }

        public void Dispose()
        {
            Stop();
            Automation.Dispose();
        }

        private void Start()
        {
            _app = Application.Launch(new ProcessStartInfo(RepoPaths.AppExe) { WorkingDirectory = AppContext.BaseDirectory });
            Main = _app.GetMainWindow(Automation, Timeout)
                   ?? throw new InvalidOperationException("ExpenseIt9.exe showed no main window.");
            // In front of whatever else is on screen, so screenshots, video and key presses see the app.
            Activate(Main);
        }

        private void Stop()
        {
            if (_app == null)
            {
                return;
            }

            try
            {
                if (!_app.HasExited)
                {
                    // Close sends WM_CLOSE to the main window; a modal dialog or MessageBox can block it, so kill after the timeout.
                    _app.Close();
                    if (!Process.GetProcessById(_app.ProcessId).WaitForExit((int)TimeSpan.FromSeconds(3).TotalMilliseconds))
                    {
                        _app.Kill();
                    }
                }
            }
            catch (ArgumentException)
            {
                // The process already exited between the checks.
            }
            finally
            {
                _app.Dispose();
                _app = null;
            }
        }
    }
}
