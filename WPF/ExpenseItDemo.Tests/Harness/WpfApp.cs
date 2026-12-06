using System;
using System.Runtime.ExceptionServices;
using System.Threading;
using System.Windows;
using System.Windows.Threading;
using ExpenseItDemo;

namespace ExpenseItDemo.Tests.Harness
{
    /// <summary>
    ///     One WPF <see cref="Application" /> per test process, running on its own STA thread.
    ///     The app loads its resources (seed data, styles) through InitializeComponent but never
    ///     calls Run, so StartupUri is ignored and no window is shown.
    /// </summary>
    public static class WpfApp
    {
        private static readonly Lazy<Dispatcher> UiDispatcher = new Lazy<Dispatcher>(Start, LazyThreadSafetyMode.ExecutionAndPublication);

        public static Dispatcher Dispatcher => UiDispatcher.Value;

        /// <summary>Runs <paramref name="action" /> on the UI thread and rethrows its exception, keeping the stack.</summary>
        public static void Run(Action action)
        {
            Run<object>(() =>
            {
                action();
                return null;
            });
        }

        /// <summary>Runs <paramref name="func" /> on the UI thread and returns its result.</summary>
        public static T Run<T>(Func<T> func)
        {
            ExceptionDispatchInfo error = null;
            var result = Dispatcher.Invoke(() =>
            {
                try
                {
                    return func();
                }
                catch (Exception ex)
                {
                    error = ExceptionDispatchInfo.Capture(ex);
                    return default;
                }
            });
            error?.Throw();
            return result;
        }

        /// <summary>
        ///     Lets queued dispatcher work (bindings, Loaded-priority callbacks, layout) finish.
        ///     Call it on the UI thread, from inside <see cref="Run" />.
        /// </summary>
        public static void DoEvents()
        {
            var frame = new DispatcherFrame();
            Dispatcher.CurrentDispatcher.BeginInvoke(DispatcherPriority.ContextIdle,
                new Action(() => frame.Continue = false));
            Dispatcher.PushFrame(frame);
        }

        private static Dispatcher Start()
        {
            Dispatcher dispatcher = null;
            Exception startError = null;
            using var ready = new ManualResetEventSlim();

            var thread = new Thread(() =>
            {
                try
                {
                    dispatcher = Dispatcher.CurrentDispatcher;
                    var app = new App { ShutdownMode = ShutdownMode.OnExplicitShutdown };
                    app.InitializeComponent();
                }
                catch (Exception ex)
                {
                    startError = ex;
                }
                finally
                {
                    ready.Set();
                }

                Dispatcher.Run();
            })
            {
                IsBackground = true,
                Name = "WPF test UI thread"
            };
            thread.SetApartmentState(ApartmentState.STA);
            thread.Start();
            ready.Wait();

            if (startError != null)
            {
                throw new InvalidOperationException("The WPF test application failed to start.", startError);
            }

            return dispatcher;
        }
    }
}
