using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>UI tests for the expense-totals spec, in the real dialog and chart window.</summary>
    [Collection(UiCollection.Name)]
    public class ExpenseTotalsUiTests
    {
        [Fact(DisplayName = "expense-totals / Total of seed data")]
        [Trait("Layer", "ui")]
        public void TotalOfSeedData() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Shot("total of the seed data");
            Assert.Equal("277", app.Total(dialog));
        });

        [Fact(DisplayName = "expense-totals / Edit a cost")]
        [Trait("Layer", "ui")]
        public void EditACost() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            Assert.Equal("277", app.Total(dialog));
            app.EditCell(app.Cell(dialog, "Taxi", 2), "80");
            app.Shot("taxi costs 80");
            Assert.Equal("287", app.WaitForTotal(dialog, "287"));
        });

        [Fact(DisplayName = "expense-totals / Chart window follows the change")]
        [Trait("Layer", "ui")]
        public void ChartWindowFollowsTheChange() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var chart = app.OpenChart(dialog);
            app.Shot("chart window shows 277");
            Assert.Equal("277", app.Total(chart));

            app.EditCell(app.Cell(dialog, "Hotel", 2), "100");
            app.Shot("hotel costs 100");
            Assert.Equal("317", app.WaitForTotal(chart, "317"));
        });

        [Fact(DisplayName = "expense-totals / Delete a row")]
        [Trait("Layer", "ui")]
        public void DeleteARow() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Cell(dialog, "Taxi", 0).Click();
            app.Press(VirtualKeyShort.DELETE);
            app.Shot("taxi deleted and the total still shows 277");
            Assert.Equal("277", app.Total(dialog));

            // Any cost change recalculates without Taxi: 12 + 45 + 90 + 61 = 208.
            app.EditCell(app.Cell(dialog, "Hotel", 2), "61");
            app.Shot("total recalculated without taxi");
            Assert.Equal("208", app.WaitForTotal(dialog, "208"));
        });

        [Fact(DisplayName = "expense-totals / Add an expense")]
        [Trait("Layer", "ui")]
        public void AddAnExpense() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.AddExpense(dialog).Click();
            app.Shot("new expense and the total still shows 277");
            Assert.Equal(6, app.GridRows(dialog).Count);
            Assert.Equal("277", app.Total(dialog));
        });
    }
}
