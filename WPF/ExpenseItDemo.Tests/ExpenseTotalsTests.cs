using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    [Collection(WpfCollection.Name)]
    public class ExpenseTotalsTests
    {
        /// <summary>The TextBlock next to "Total Expenses ($):" whose Text is bound to TotalExpenses.</summary>
        private static TextBlock TotalDisplay(Window window)
        {
            var match = LogicalDescendants(window)
                .OfType<TextBlock>()
                .Where(t => BindingOperations.GetBinding(t, TextBlock.TextProperty)?.Path?.Path == "TotalExpenses")
                .ToList();
            Assert.Single(match);
            return match[0];
        }

        private static System.Collections.Generic.IEnumerable<DependencyObject> LogicalDescendants(DependencyObject root)
        {
            foreach (var child in LogicalTreeHelper.GetChildren(root).OfType<DependencyObject>())
            {
                yield return child;
                foreach (var d in LogicalDescendants(child))
                {
                    yield return d;
                }
            }
        }

        /// <summary>
        ///     An unshown Window does not measure its content, so lay out the grid itself to realize its rows.
        /// </summary>
        private static DataGrid LayoutGrid(Window window)
        {
            var grid = (DataGrid)window.FindName("expenseDataGrid1");
            Assert.NotNull(grid);
            grid.ApplyTemplate();
            grid.Measure(new Size(800, 400));
            grid.Arrange(new Rect(0, 0, 800, 400));
            grid.UpdateLayout();
            WpfApp.DoEvents();
            return grid;
        }

        /// <summary>Edits the Cost cell of <paramref name="item" />'s row in the grid and commits the row.</summary>
        private static void EditCostInGrid(DataGrid grid, LineItem item, string text)
        {
            var row = (DataGridRow)grid.ItemContainerGenerator.ContainerFromItem(item);
            Assert.NotNull(row);
            var cell = (DataGridCell)grid.Columns[2].GetCellContent(row)?.Parent;
            Assert.NotNull(cell);
            grid.CurrentCell = new DataGridCellInfo(cell);
            Assert.True(grid.BeginEdit());
            WpfApp.DoEvents();

            var editor = (TextBox)grid.Columns[2].GetCellContent(row);
            editor.Text = text;
            Assert.True(grid.CommitEdit(DataGridEditingUnit.Row, true));
            WpfApp.DoEvents();
        }

        private static LineItem Item(ExpenseReport report, string description)
        {
            return report.LineItems.Single(i => i.Description == description);
        }

        [Fact(DisplayName = "expense-totals / Total of seed data")]
        [Trait("Layer", "window")]
        public void TotalOfSeedData()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                Assert.Equal(new[] { 12, 45, 90, 70, 60 }, report.LineItems.Select(i => i.Cost));

                var dialog = new CreateExpenseReportDialogBox();
                try
                {
                    WpfApp.DoEvents();
                    Assert.Equal("277", TotalDisplay(dialog).Text);
                }
                finally
                {
                    dialog.Close();
                }
            });
        }

        [Fact(DisplayName = "expense-totals / Edit a cost")]
        [Trait("Layer", "window")]
        public void EditACost()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                try
                {
                    var grid = LayoutGrid(dialog);
                    var total = TotalDisplay(dialog);
                    Assert.Equal("277", total.Text);

                    var taxi = Item(report, "Taxi");
                    EditCostInGrid(grid, taxi, "80");

                    Assert.Equal(80, taxi.Cost);
                    Assert.Equal("287", total.Text);
                }
                finally
                {
                    dialog.Close();
                }
            });
        }

        [Fact(DisplayName = "expense-totals / Chart window follows the change")]
        [Trait("Layer", "window")]
        public void ChartWindowFollowsTheChange()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                var chart = new ViewChartWindow();
                try
                {
                    var grid = LayoutGrid(dialog);
                    var chartTotal = TotalDisplay(chart);
                    Assert.Equal("277", chartTotal.Text);

                    EditCostInGrid(grid, Item(report, "Hotel"), "100");

                    Assert.Equal("317", chartTotal.Text);
                    Assert.Equal("317", TotalDisplay(dialog).Text);
                }
                finally
                {
                    chart.Close();
                    dialog.Close();
                }
            });
        }

        [Fact(DisplayName = "expense-totals / Delete a row")]
        [Trait("Layer", "window")]
        [Trait("Gap", "true")]
        public void DeleteARow()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                try
                {
                    var grid = LayoutGrid(dialog);
                    var total = TotalDisplay(dialog);
                    Assert.Equal("277", total.Text);

                    // The Delete key runs DataGrid.DeleteCommand on the selected row.
                    var taxi = Item(report, "Taxi");
                    grid.SelectedItem = taxi;
                    Assert.True(DataGrid.DeleteCommand.CanExecute(null, grid));
                    DataGrid.DeleteCommand.Execute(null, grid);
                    WpfApp.DoEvents();

                    Assert.DoesNotContain(taxi, report.LineItems);
                    Assert.Equal("277", total.Text);

                    // Any cost change recalculates without "Taxi": 277 - 70 = 207, plus 1 for the edit.
                    Item(report, "Hotel").Cost = 61;
                    WpfApp.DoEvents();
                    Assert.Equal("208", total.Text);
                }
                finally
                {
                    dialog.Close();
                }
            });
        }

        [Fact(DisplayName = "expense-totals / Add an expense")]
        [Trait("Layer", "window")]
        public void AddAnExpense()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                try
                {
                    LayoutGrid(dialog);
                    var total = TotalDisplay(dialog);
                    Assert.Equal("277", total.Text);

                    var add = (Button)dialog.FindName("addExpenseButton");
                    add.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
                    WpfApp.DoEvents();

                    Assert.Equal(6, report.LineItems.Count);
                    Assert.Equal(0, report.LineItems.Last().Cost);
                    Assert.Equal(277, report.TotalExpenses);
                    Assert.Equal("277", total.Text);
                }
                finally
                {
                    dialog.Close();
                }
            });
        }
    }
}
