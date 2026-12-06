using System;
using System.Linq;
using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>UI tests for the application-shell spec, against the real ExpenseIt9.exe.</summary>
    [Collection(UiCollection.Name)]
    public class ApplicationShellUiTests
    {
        [Fact(DisplayName = "application-shell / Launch the application")]
        [Trait("Layer", "ui")]
        public void LaunchTheApplication() => Ui.Run(app =>
        {
            app.Shot("main window after start");
            Assert.Equal(Screens.AppTitle, app.Main.Title);

            var hwnd = app.Main.Properties.NativeWindowHandle.ValueOrDefault;
            var bounds = app.Main.BoundingRectangle;
            var work = Display.WorkArea(hwnd);
            var scale = Display.Scale(hwnd);

            // Centered on the screen, as a user sees it: the window's center is within 2.5 % of the work area's size
            // of its center. Exact pixels differ: the bounds include invisible resize borders, and WPF centers the
            // window before SizeToContent settles its size (about 20 DIP off at 150 % scaling).
            var dx = bounds.Left + bounds.Width / 2.0 - (work.Left + work.Width / 2.0);
            var dy = bounds.Top + bounds.Height / 2.0 - (work.Top + work.Height / 2.0);
            Assert.True(Math.Abs(dx) <= work.Width * 0.025 && Math.Abs(dy) <= work.Height * 0.025,
                $"The window's center is {dx / scale:0} x {dy / scale:0} DIP from the screen's center.");

            // At least 480 x 260 device-independent pixels.
            Assert.True(bounds.Width >= 480 * scale - 1, $"Width {bounds.Width / scale:0} DIP is below 480.");
            Assert.True(bounds.Height >= 260 * scale - 1, $"Height {bounds.Height / scale:0} DIP is below 260.");
        });

        [Fact(DisplayName = "application-shell / Windows share one report")]
        [Trait("Layer", "ui")]
        public void WindowsShareOneReport() => Ui.Run(app =>
        {
            app.SetText(app.Email(), "jane@contoso.com");
            app.Shot("email changed in the main window");

            var dialog = app.OpenDialog();
            app.Shot("dialog shows the same alias");
            Assert.Equal("jane@contoso.com", Screens.TextOf(app.ById(dialog, "aliasTextBox")));
        });

        [Fact(DisplayName = "application-shell / Data is not persisted")]
        [Trait("Layer", "ui")]
        public void DataIsNotPersisted() => Ui.Run(app =>
        {
            app.SetText(app.Email(), "jane@contoso.com");
            app.SetText(app.EmployeeNumber(), "12345");
            var dialog = app.OpenDialog();
            app.AddExpense(dialog).Click();
            app.Shot("report changed");
            Assert.Equal(6, app.GridRows(dialog).Count);
            app.DialogButton(dialog, "Cancel").Click();
            Assert.True(app.WaitUntilClosed(Screens.DialogTitle));

            app.Step("close and start again");
            app.Restart();
            app.Shot("after restart");
            Assert.Equal("Someone@example.com", Screens.TextOf(app.Email()));
            Assert.Equal("57304", Screens.TextOf(app.EmployeeNumber()));

            dialog = app.OpenDialog();
            app.Shot("seed line items are back");
            Assert.Equal(5, app.GridRows(dialog).Count);
        });

        [Fact(DisplayName = "application-shell / Open the File menu")]
        [Trait("Layer", "ui")]
        public void OpenTheFileMenu() => Ui.Run(app =>
        {
            var file = app.OpenMenu("File");
            app.Shot("file menu open");
            Assert.Equal(new[] { "Create Expense Report...", "---", "Exit" }, app.MenuEntries(file));
        });

        [Fact(DisplayName = "application-shell / Open the Help menu")]
        [Trait("Layer", "ui")]
        public void OpenTheHelpMenu() => Ui.Run(app =>
        {
            var help = app.OpenMenu("Help");
            app.Shot("help menu open");
            Assert.Equal(new[] { "About ExpenseIt Standalone" }, app.MenuEntries(help));
        });

        // Gap: the spec says the dialog opens centered on the main window. The real app centers it as if it were only
        // its minimum size (600 x 500 DIP), before SizeToContent widens it, so it sits off center by half the extra
        // size (about 88 DIP to the right). This test pins that until a change settles the spec.
        [Fact(DisplayName = "application-shell / Open the dialog with the keyboard shortcut")]
        [Trait("Layer", "ui")]
        [Trait("Gap", "true")]
        public void OpenTheDialogWithTheKeyboardShortcut() => Ui.Run(app =>
        {
            app.Activate(app.Main);
            app.Chord(VirtualKeyShort.CONTROL, VirtualKeyShort.SHIFT, VirtualKeyShort.KEY_C);
            var dialog = app.WaitForWindow(Screens.DialogTitle);
            app.Shot("dialog opened with ctrl shift c");

            // Modal: ShowDialog disables the owner while the dialog is open.
            Assert.True(app.MainIsBlocked(), "The main window is still enabled, so the dialog is not modal.");

            // Centered on the main window as if the dialog were its minimum size: off center by half the extra size.
            var owner = app.Main.BoundingRectangle;
            var bounds = dialog.BoundingRectangle;
            var scale = Display.Scale(app.Main.Properties.NativeWindowHandle.ValueOrDefault);
            var tolerance = 8 * scale;
            var dx = bounds.Left + bounds.Width / 2.0 - (owner.Left + owner.Width / 2.0);
            var dy = bounds.Top + bounds.Height / 2.0 - (owner.Top + owner.Height / 2.0);
            var expectedDx = Math.Max(0, bounds.Width - 600 * scale) / 2;
            var expectedDy = Math.Max(0, bounds.Height - 500 * scale) / 2;
            Assert.True(Math.Abs(dx - expectedDx) <= tolerance && Math.Abs(dy - expectedDy) <= tolerance,
                $"Dialog center is {dx / scale:0} x {dy / scale:0} DIP from the main window's center; " +
                $"pinned gap expects {expectedDx / scale:0} x {expectedDy / scale:0} DIP.");
        });

        [Fact(DisplayName = "application-shell / Open the dialog from the button")]
        [Trait("Layer", "ui")]
        public void OpenTheDialogFromTheButton() => Ui.Run(app =>
        {
            app.Shot("main window");
            app.OpenDialog();
            app.Shot("dialog opened from the button");
            Assert.True(app.MainIsBlocked(), "The main window is still enabled, so the dialog is not modal.");
        });

        [Fact(DisplayName = "application-shell / Exit the application")]
        [Trait("Layer", "ui")]
        public void ExitTheApplication() => Ui.Run(app =>
        {
            var file = app.OpenMenu("File");
            app.Shot("file menu open");
            app.ByName(file, "Exit", FlaUI.Core.Definitions.ControlType.MenuItem).Click();

            Assert.True(FlaUI.Core.Tools.Retry.WhileFalse(() => app.HasExited, AppSession.Timeout).Success,
                "The application is still running after File > Exit.");
        });

        [Fact(DisplayName = "application-shell / Show the About box")]
        [Trait("Layer", "ui")]
        public void ShowTheAboutBox() => Ui.Run(app =>
        {
            app.ChooseMenu("Help", "About ExpenseIt Standalone");
            var box = app.WaitForMessageBox(Screens.AppTitle);
            app.Shot("about box");
            Assert.Contains("ExpenseIt Standalone Sample Application, by the WPF SDK", Screens.MessageText(box));
            Assert.Equal(new[] { "OK" }, Screens.MessageButtons(box));

            app.ByName(box, "OK", FlaUI.Core.Definitions.ControlType.Button).Click();
            Assert.True(FlaUI.Core.Tools.Retry.WhileTrue(() => app.HasMessageBox(), AppSession.Timeout).Success,
                "The About box is still open after OK.");
            app.Shot("about box closed");
        });
    }
}
