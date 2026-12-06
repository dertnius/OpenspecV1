using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     expense-report-submission. OK always shows a MessageBox and Cancel sets DialogResult, which needs a modal
    ///     dialog, so most scenarios are manual (see scenario-coverage.md).
    /// </summary>
    [Collection(WpfCollection.Name)]
    public class ExpenseReportSubmissionTests
    {
        // Partial: Cancel itself is not pressed, because setting DialogResult on a dialog that was not opened with
        // ShowDialog throws. The test checks that Cancel is the dialog's cancel button and that nothing undoes the
        // added line item when the dialog is opened again.
        [Fact(DisplayName = "expense-report-submission / Cancel after adding an expense")]
        [Trait("Layer", "window")]
        public void CancelAfterAddingAnExpense()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                Assert.Equal(5, report.LineItems.Count);

                var dialog = new CreateExpenseReportDialogBox();
                var add = (Button)dialog.FindName("addExpenseButton");
                add.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
                WpfApp.DoEvents();

                var cancel = LogicalButtons(dialog).Single(b => b.IsCancel);
                Assert.Contains("Cancel", cancel.Content?.ToString() ?? AccessTextOf(cancel));
                dialog.Close();

                var reopened = new CreateExpenseReportDialogBox();
                var shown = (ExpenseReport)reopened.DataContext;
                Assert.Same(report, shown);
                Assert.Equal(6, shown.LineItems.Count);
                reopened.Close();
            });
        }

        private static string AccessTextOf(Button button)
        {
            return button.Content is FrameworkElement element
                ? string.Concat(LogicalTreeTexts(element))
                : string.Empty;
        }

        private static System.Collections.Generic.IEnumerable<string> LogicalTreeTexts(DependencyObject root)
        {
            if (root is AccessText accessText) yield return accessText.Text;
            if (root is TextBlock textBlock) yield return textBlock.Text;
            foreach (var child in LogicalTreeHelper.GetChildren(root).OfType<DependencyObject>())
            {
                foreach (var text in LogicalTreeTexts(child)) yield return text;
            }
        }

        private static System.Collections.Generic.IEnumerable<Button> LogicalButtons(DependencyObject root)
        {
            if (root is Button button) yield return button;
            foreach (var child in LogicalTreeHelper.GetChildren(root).OfType<DependencyObject>())
            {
                foreach (var b in LogicalButtons(child)) yield return b;
            }
        }
    }
}
