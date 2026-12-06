using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     Characterization tests for the application-shell spec.
    ///     No window is ever shown: the tests inspect the declared window properties, the menu tree
    ///     and the command wiring. Commands that open a dialog or a message box are never executed.
    /// </summary>
    [Collection(WpfCollection.Name)]
    public class ApplicationShellTests
    {
        private static string StripAccessKey(object header) => ((string)header).Replace("_", string.Empty);

        private static MenuItem TopMenu(MainWindow window, string header)
        {
            var menu = (Menu)FindLogical(window, d => d is Menu);
            return menu.Items.OfType<MenuItem>().Single(m => (string)m.Header == header);
        }

        private static DependencyObject FindLogical(DependencyObject root, Func<DependencyObject, bool> match)
        {
            if (match(root)) return root;
            foreach (var child in LogicalTreeHelper.GetChildren(root).OfType<DependencyObject>())
            {
                var found = FindLogical(child, match);
                if (found != null) return found;
            }

            return null;
        }

        // Partial: the window is not shown. Checks StartupUri and the declared title, startup location and size limits.
        [Fact(DisplayName = "application-shell / Launch the application")]
        [Trait("Layer", "window")]
        public void LaunchTheApplication()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                Assert.EndsWith("/MainWindow.xaml", Application.Current.StartupUri.OriginalString);

                var window = new MainWindow();
                Assert.Equal("ExpenseIt Standalone", window.Title);
                Assert.Equal(WindowStartupLocation.CenterScreen, window.WindowStartupLocation);
                Assert.Equal(480, window.MinWidth);
                Assert.Equal(260, window.MinHeight);
                Assert.Equal(SizeToContent.WidthAndHeight, window.SizeToContent);
                window.Close();
            });
        }

        [Fact(DisplayName = "application-shell / Windows share one report")]
        [Trait("Layer", "window")]
        public void WindowsShareOneReport()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var main = new MainWindow();
                var email = (TextBox)main.FindName("emailTextBox");
                email.Text = "jane@contoso.com";
                WpfApp.DoEvents();

                var dialog = new CreateExpenseReportDialogBox();
                WpfApp.DoEvents();
                var alias = (TextBox)dialog.FindName("aliasTextBox");

                Assert.Same(main.DataContext, dialog.DataContext);
                Assert.Equal("jane@contoso.com", Seed.Current.Alias);
                Assert.Equal("jane@contoso.com", alias.Text);

                dialog.Close();
                main.Close();
            });
        }

        [Fact(DisplayName = "application-shell / Open the File menu")]
        [Trait("Layer", "window")]
        public void OpenTheFileMenu()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var file = TopMenu(window, "_File");

                Assert.Equal(3, file.Items.Count);
                var create = Assert.IsType<MenuItem>(file.Items[0]);
                Assert.IsType<Separator>(file.Items[1]);
                var exit = Assert.IsType<MenuItem>(file.Items[2]);

                Assert.Same(MainWindow.CreateExpenseReportCommand, create.Command);
                Assert.Same(MainWindow.ExitCommand, exit.Command);
                Assert.Equal("Create Expense Report...", StripAccessKey(create.Header));
                Assert.Equal("Exit", StripAccessKey(exit.Header));
                window.Close();
            });
        }

        [Fact(DisplayName = "application-shell / Open the Help menu")]
        [Trait("Layer", "window")]
        public void OpenTheHelpMenu()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var help = TopMenu(window, "_Help");

                var about = Assert.IsType<MenuItem>(Assert.Single(help.Items));
                Assert.Same(MainWindow.AboutCommand, about.Command);
                Assert.Equal("About ExpenseIt Standalone", StripAccessKey(about.Header));
                window.Close();
            });
        }

        // Partial: the command is never executed (it calls ShowDialog). Checks the Ctrl+Shift+C gesture, that the main
        // window handles the command, and that the dialog is declared to center on its owner.
        [Fact(DisplayName = "application-shell / Open the dialog with the keyboard shortcut")]
        [Trait("Layer", "window")]
        public void OpenTheDialogWithTheKeyboardShortcut()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();

                var gesture = Assert.IsType<KeyGesture>(Assert.Single(MainWindow.CreateExpenseReportCommand.InputGestures));
                Assert.Equal(Key.C, gesture.Key);
                Assert.Equal(ModifierKeys.Control | ModifierKeys.Shift, gesture.Modifiers);
                Assert.Contains(window.CommandBindings.Cast<CommandBinding>(),
                    b => b.Command == MainWindow.CreateExpenseReportCommand);
                Assert.True(MainWindow.CreateExpenseReportCommand.CanExecute(null, window));

                var dialog = new CreateExpenseReportDialogBox();
                Assert.Equal(WindowStartupLocation.CenterOwner, dialog.WindowStartupLocation);
                dialog.Close();
                window.Close();
            });
        }

        // Partial: the button is never clicked (it calls ShowDialog). Checks that the button raises the command and
        // that the command can execute from the button.
        [Fact(DisplayName = "application-shell / Open the dialog from the button")]
        [Trait("Layer", "window")]
        public void OpenTheDialogFromTheButton()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var button = (Button)window.FindName("createExpenseReportButton");

                Assert.Same(MainWindow.CreateExpenseReportCommand, button.Command);
                Assert.Equal("Create Expense Report", StripAccessKey(((string)button.Content).Trim()));
                Assert.True(MainWindow.CreateExpenseReportCommand.CanExecute(null, button));
                window.Close();
            });
        }

        // Partial: checks that Exit closes the main window. "The application ends" is not observable here: the
        // harness keeps the app alive with explicit shutdown, and App.xaml relies on the default OnLastWindowClose.
        [Fact(DisplayName = "application-shell / Exit the application")]
        [Trait("Layer", "window")]
        public void ExitTheApplication()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var closed = false;
                window.Closed += (s, e) => closed = true;

                MainWindow.ExitCommand.Execute(null, window);

                Assert.True(closed);
            });
        }
    }
}
