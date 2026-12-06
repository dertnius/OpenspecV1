using System.Linq;
using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.AutomationElements;
using FlaUI.Core.Definitions;
using FlaUI.Core.Tools;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>
    ///     UI tests for the ui-accessibility spec: what UI Automation (and so a screen reader) sees, real access keys,
    ///     arrow keys and tooltips. The two high-contrast scenarios stay manual.
    /// </summary>
    [Collection(UiCollection.Name)]
    public class UiAccessibilityUiTests
    {
        [Fact(DisplayName = "ui-accessibility / Screen reader reads the email field")]
        [Trait("Layer", "ui")]
        public void ScreenReaderReadsTheEmailField() => Ui.Run(app =>
        {
            app.Email().Click();
            app.Shot("focus on the email field");
            var focused = app.Focused();
            Assert.Equal(ControlType.Edit, focused.ControlType);
            Assert.Equal("Email", focused.Name);
        });

        [Fact(DisplayName = "ui-accessibility / Cost center items are named")]
        [Trait("Layer", "ui")]
        public void CostCenterItemsAreNamed() => Ui.Run(app =>
        {
            var combo = app.CostCenter();
            combo.Click();
            app.Settle();
            var names = Retry.WhileEmpty(() => combo.FindAllDescendants(cf => cf.ByControlType(ControlType.ListItem)), AppSession.Timeout)
                .Result.Select(i => i.Name).ToArray();
            Assert.Equal(new[] { "Sales", "Marketing", "Human Resources", "Research and Development" }, names);

            app.Press(VirtualKeyShort.DOWN);
            app.Shot("moving through the cost centers");
            Assert.Equal("Marketing", app.Focused().Name);
        });

        [Fact(DisplayName = "ui-accessibility / Invalid employee number")]
        [Trait("Layer", "ui")]
        public void InvalidEmployeeNumber() => Ui.Run(app =>
        {
            app.SetText(app.EmployeeNumber(), "123");
            app.Shot("employee number 123");
            Assert.Equal("Number must be 5 digits long.", Screens.HelpText(app.EmployeeNumber()));
        });

        [Fact(DisplayName = "ui-accessibility / Open the File menu with the keyboard")]
        [Trait("Layer", "ui")]
        public void OpenTheFileMenuWithTheKeyboard() => Ui.Run(app =>
        {
            app.Activate(app.Main);
            app.Chord(VirtualKeyShort.ALT, VirtualKeyShort.KEY_F);
            app.Shot("file menu opened with alt f");
            var file = app.ByName(app.Main, "File", ControlType.MenuItem);
            Assert.True(Retry.WhileFalse(() => file.Patterns.ExpandCollapse.Pattern.ExpandCollapseState.Value == ExpandCollapseState.Expanded,
                AppSession.Timeout).Success, "The File menu did not open.");
            Assert.Contains("Exit", app.MenuEntries(file.AsMenuItem()));
        });

        [Fact(DisplayName = "ui-accessibility / Jump to the employee number")]
        [Trait("Layer", "ui")]
        public void JumpToTheEmployeeNumber() => Ui.Run(app =>
        {
            app.Activate(app.Main);
            app.Chord(VirtualKeyShort.ALT, VirtualKeyShort.KEY_N);
            app.Shot("focus moved with alt n");
            Assert.True(app.HasFocusWithin(app.EmployeeNumber()), "Focus is not in the Employee Number field.");
        });

        [Fact(DisplayName = "ui-accessibility / Add an expense with the keyboard")]
        [Trait("Layer", "ui")]
        public void AddAnExpenseWithTheKeyboard() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Activate(dialog);
            app.Chord(VirtualKeyShort.ALT, VirtualKeyShort.KEY_E);
            app.Shot("expense added with alt e");
            Assert.Equal(6, app.GridRows(dialog).Count);
        });

        [Fact(DisplayName = "ui-accessibility / Press Alt+C in the dialog")]
        [Trait("Layer", "ui")]
        public void PressAltCInTheDialog() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Activate(dialog);
            app.Chord(VirtualKeyShort.ALT, VirtualKeyShort.KEY_C);
            app.Shot("after alt c");

            var costCenter = app.ById(dialog, "costCenterTextBox");
            var cancel = app.DialogButton(dialog, "Cancel");
            Assert.True(app.HasFocusWithin(costCenter) || app.HasFocusWithin(cancel),
                $"Focus is on '{app.Focused().Name}', not the Cost Center field or Cancel.");
            Assert.True(app.HasWindow(Screens.DialogTitle), "Alt+C activated Cancel: the dialog closed.");
        });

        [Fact(DisplayName = "ui-accessibility / Hover over the create button")]
        [Trait("Layer", "ui")]
        public void HoverOverTheCreateButton() => Ui.Run(app =>
        {
            var tip = app.Hover(app.CreateButton());
            app.Shot("tooltip over create expense report");
            Assert.Equal("Opens a dialog for creating expense report", tip);
        });

        [Fact(DisplayName = "ui-accessibility / Wrap around the radio group")]
        [Trait("Layer", "ui")]
        public void WrapAroundTheRadioGroup() => Ui.Run(app =>
        {
            app.EmployeeType("Vendor").Click();
            Assert.True(app.HasFocusWithin(app.EmployeeType("Vendor")), "Vendor does not have keyboard focus.");
            app.Shot("vendor has focus");

            app.Press(VirtualKeyShort.RIGHT);
            app.Shot("after right arrow");
            Assert.True(app.HasFocusWithin(app.EmployeeType("FTE")), $"Focus is on '{app.Focused().Name}', not FTE.");
        });
    }
}
