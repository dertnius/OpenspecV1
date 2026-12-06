using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.AutomationElements;
using FlaUI.Core.Definitions;
using FlaUI.Core.Tools;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>UI tests for the expense-report-submission spec: OK, Cancel, Enter and the MessageBoxes.</summary>
    [Collection(UiCollection.Name)]
    public class ExpenseReportSubmissionUiTests
    {
        private const string Created = "Expense Report Created!";

        [Fact(DisplayName = "expense-report-submission / Submit with an invalid cost")]
        [Trait("Layer", "ui")]
        public void SubmitWithAnInvalidCost() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.EditCell(app.Cell(dialog, "Taxi", 2), "abc");
            app.Shot("cost cell holds abc");

            app.DialogButton(dialog, "OK").Click();
            var box = app.WaitForMessageBox("Error");
            app.Shot("error message");
            Assert.Contains("Please, fix the errors.", Screens.MessageText(box));

            Dismiss(app, box);
            app.Shot("dialog still open");
            Assert.True(app.HasWindow(Screens.DialogTitle), "The dialog closed after the error.");
        });

        [Fact(DisplayName = "expense-report-submission / Submit a valid report")]
        [Trait("Layer", "ui")]
        public void SubmitAValidReport() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.DialogButton(dialog, "OK").Click();
            var box = app.WaitForMessageBox(Screens.AppTitle);
            app.Shot("expense report created message");
            Assert.Contains(Created, Screens.MessageText(box));

            Dismiss(app, box);
            Assert.True(app.WaitUntilClosed(Screens.DialogTitle), "The dialog stayed open after OK.");
            app.Shot("dialog closed");
        });

        [Fact(DisplayName = "expense-report-submission / Press Enter in a read-only field")]
        [Trait("Layer", "ui")]
        public void PressEnterInAReadOnlyField() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var alias = app.ById(dialog, "aliasTextBox");
            alias.Click();
            Assert.True(app.HasFocusWithin(alias), "Email Alias does not have focus.");
            app.Shot("focus on email alias");

            app.Press(VirtualKeyShort.ENTER);
            var box = app.WaitForMessageBox(Screens.AppTitle);
            app.Shot("enter ran ok");
            Assert.Contains(Created, Screens.MessageText(box));
            Dismiss(app, box);
            Assert.True(app.WaitUntilClosed(Screens.DialogTitle), "The dialog stayed open after OK.");
        });

        [Fact(DisplayName = "expense-report-submission / Press Enter on Add Expense")]
        [Trait("Layer", "ui")]
        public void PressEnterOnAddExpense() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var add = app.AddExpense(dialog);
            add.Focus();
            Assert.True(app.HasFocusWithin(add), "Add Expense does not have focus.");
            app.Shot("focus on add expense");

            app.Press(VirtualKeyShort.ENTER);
            app.Shot("enter added a row");
            Assert.Equal(6, app.GridRows(dialog).Count);
            Assert.False(app.HasMessageBox(), "OK ran: a message box is shown.");
            Assert.True(app.HasWindow(Screens.DialogTitle), "The dialog closed.");
        });

        [Fact(DisplayName = "expense-report-submission / Cancel after adding an expense")]
        [Trait("Layer", "ui")]
        public void CancelAfterAddingAnExpense() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            Assert.Equal(5, app.GridRows(dialog).Count);
            app.AddExpense(dialog).Click();
            app.Shot("expense added");
            app.DialogButton(dialog, "Cancel").Click();
            Assert.True(app.WaitUntilClosed(Screens.DialogTitle), "Cancel did not close the dialog.");

            dialog = app.OpenDialog();
            app.Shot("reopened with six items");
            Assert.Equal(6, app.GridRows(dialog).Count);
        });

        [Fact(DisplayName = "expense-report-submission / Reopen after OK")]
        [Trait("Layer", "ui")]
        public void ReopenAfterOk() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var before = app.GridRows(dialog);
            app.DialogButton(dialog, "OK").Click();
            Dismiss(app, app.WaitForMessageBox(Screens.AppTitle));
            Assert.True(app.WaitUntilClosed(Screens.DialogTitle), "The dialog stayed open after OK.");

            dialog = app.OpenDialog();
            app.Shot("same line items after reopening");
            Assert.Equal(before, app.GridRows(dialog));
            Assert.Equal(ExpenseLineItemsUiTests.Seed, app.GridRows(dialog));
        });

        private static void Dismiss(AppSession app, Window box)
        {
            app.ByName(box, "OK", ControlType.Button).Click();
            Assert.True(Retry.WhileTrue(() => app.HasMessageBox(), AppSession.Timeout).Success, "The message box did not close.");
            app.Settle();
        }
    }
}
