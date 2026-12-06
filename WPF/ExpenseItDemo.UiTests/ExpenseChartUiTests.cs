using System.Linq;
using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.Tools;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>UI tests for the expense-chart spec: the chart window and the preview in the "View Chart" button.</summary>
    [Collection(UiCollection.Name)]
    public class ExpenseChartUiTests
    {
        private static readonly string[] SeedOrder = { "Mexican Lunch", "Italian Dinner", "Developer Conference", "Taxi", "Hotel" };

        [Fact(DisplayName = "expense-chart / Chart follows the grid's sort order")]
        [Trait("Layer", "ui")]
        public void ChartFollowsTheGridsSortOrder() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.ExpenseGrid(dialog).Header.Columns.Single(c => c.Text == "Cost").Click();
            app.Shot("grid sorted by cost");

            var chart = app.OpenChart(dialog);
            app.Shot("chart window in cost order");
            Assert.Equal(new[] { "Mexican Lunch", "Italian Dinner", "Hotel", "Taxi", "Developer Conference" },
                app.ChartBars(app.ChartIn(chart)).Select(b => b.Description).ToArray());
        });

        [Fact(DisplayName = "expense-chart / Chart of the seed data")]
        [Trait("Layer", "ui")]
        public void ChartOfTheSeedData() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var chart = app.OpenChart(dialog);
            app.Shot("chart of the seed data");

            var bars = app.ChartBars(app.ChartIn(chart));
            Assert.Equal(SeedOrder, bars.Select(b => b.Description).ToArray());
            var tallest = bars.OrderBy(b => b.Top).First();
            Assert.Equal("Developer Conference", tallest.Description);
        });

        [Fact(DisplayName = "expense-chart / Preview reflects new items")]
        [Trait("Layer", "ui")]
        public void PreviewReflectsNewItems() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Shot("preview with five bars");
            Assert.Equal(5, app.ChartBars(app.ViewChart(dialog)).Count);

            app.AddExpense(dialog).Click();
            app.Shot("preview with a sixth bar");
            var bars = app.ChartBars(app.ViewChart(dialog));
            Assert.Equal(6, bars.Count);
            Assert.Equal(("(Description)", "0"), (bars[5].Description, bars[5].Cost));
        });

        [Fact(DisplayName = "expense-chart / Open and close the chart window")]
        [Trait("Layer", "ui")]
        public void OpenAndCloseTheChartWindow() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var chart = app.OpenChart(dialog);
            app.Shot("chart window open");
            Assert.Equal(5, app.ChartBars(app.ChartIn(chart)).Count);
            Assert.Equal("277", app.Total(chart));

            // Esc closes it.
            app.Activate(chart);
            app.Press(VirtualKeyShort.ESCAPE);
            Assert.True(app.WaitUntilClosed(Screens.ChartTitle), "Esc did not close the chart window.");
            app.Shot("closed with esc");

            // So does Close.
            chart = app.OpenChart(dialog);
            app.ByName(chart, "Close", FlaUI.Core.Definitions.ControlType.Button).Click();
            Assert.True(app.WaitUntilClosed(Screens.ChartTitle), "Close did not close the chart window.");
            app.Shot("closed with the close button");
        });

        [Fact(DisplayName = "expense-chart / Chart windows close with the dialog")]
        [Trait("Layer", "ui")]
        public void ChartWindowsCloseWithTheDialog() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.OpenChart(dialog);
            app.OpenChart(dialog);
            app.Shot("two chart windows open");
            Assert.Equal(2, app.AppWindows().Count(w => w.Name == Screens.ChartTitle));

            app.DialogButton(dialog, "Cancel").Click();
            Assert.True(app.WaitUntilClosed(Screens.DialogTitle), "The dialog did not close.");
            Assert.True(app.WaitUntilClosed(Screens.ChartTitle), "A chart window stayed open after the dialog closed.");
            app.Shot("dialog and chart windows closed");
        });

        [Fact(DisplayName = "expense-chart / Cost change updates the bar")]
        [Trait("Layer", "ui")]
        public void CostChangeUpdatesTheBar() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var chart = app.OpenChart(dialog);
            var before = app.ChartBars(app.ChartIn(chart)).Single(b => b.Description == "Taxi");
            app.Shot("taxi bar at 70");
            Assert.Equal("70", before.Cost);

            app.EditCell(app.Cell(dialog, "Taxi", 2), "20");
            var after = Retry.WhileNull(() =>
            {
                var bar = app.ChartBars(app.ChartIn(chart)).Single(b => b.Description == "Taxi");
                return bar.Cost == "20" ? (object)bar : null;
            }, AppSession.Timeout).Result;
            app.Shot("taxi bar at 20");

            var taxi = app.ChartBars(app.ChartIn(chart)).Single(b => b.Description == "Taxi");
            Assert.NotNull(after);
            Assert.Equal("20", taxi.Cost);
            Assert.True(taxi.Top > before.Top, "The Taxi bar did not get shorter.");
        });
    }
}
