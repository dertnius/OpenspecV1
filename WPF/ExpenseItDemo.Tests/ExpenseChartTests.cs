using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Shapes;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>Characterization tests for the <c>expense-chart</c> spec.</summary>
    [Collection(WpfCollection.Name)]
    public class ExpenseChartTests
    {
        // The sort is a real Cost-header click in the dialog's grid (DataGridColumnHeader.OnClick, invoked as the
        // mouse would). Then a new chart window is built, laid out but not shown.
        [Fact(DisplayName = "expense-chart / Chart follows the grid's sort order")]
        [Trait("Layer", "window")]
        public void ChartFollowsTheGridsSortOrder()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                var dialogHost = ExpenseLineItemsTests.LayOut(dialog);
                var grid = ExpenseLineItemsTests.VisualDescendants<DataGrid>(dialogHost).Single();
                var costHeader = ExpenseLineItemsTests.VisualDescendants<DataGridColumnHeader>(grid)
                    .Single(h => h.Column != null && (string)h.Column.Header == "Cost");
                typeof(ButtonBase).GetMethod("OnClick", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)!
                    .Invoke(costHeader, null);
                WpfApp.DoEvents();

                var chartWindow = new ViewChartWindow();
                var chart = Chart(ExpenseLineItemsTests.LayOut(chartWindow));
                Assert.Equal(
                    new[] { "Mexican Lunch", "Italian Dinner", "Hotel", "Taxi", "Developer Conference" },
                    chart.Items.Cast<LineItem>().Select(i => i.Description));
                Assert.Equal(new[] { "Mexican Lunch", "Italian Dinner", "Developer Conference", "Taxi", "Hotel" },
                    report.LineItems.Select(i => i.Description));

                chartWindow.Close();
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-chart / Chart of the seed data")]
        [Trait("Layer", "window")]
        public void ChartOfTheSeedData()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new ViewChartWindow();
                var host = ExpenseLineItemsTests.LayOut(window);
                var chart = Chart(host);

                var bars = Bars(chart);
                Assert.Equal(new[] { "Mexican Lunch", "Italian Dinner", "Developer Conference", "Taxi", "Hotel" },
                    bars.Select(b => b.Label));
                Assert.Equal(new[] { "12", "45", "90", "70", "60" }, bars.Select(b => b.CostLabel));
                // Each bar is sized to its cost before the chart is scaled uniformly, so heights are proportional.
                Assert.Equal(new[] { 12.0, 45, 90, 70, 60 }, bars.Select(b => b.Height));
                var tallest = bars.OrderByDescending(b => b.Height).First();
                Assert.Equal("Developer Conference", tallest.Label);
                window.Close();
            });
        }

        [Fact(DisplayName = "expense-chart / Preview reflects new items")]
        [Trait("Layer", "window")]
        public void PreviewReflectsNewItems()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                ExpenseLineItemsTests.LayOut(dialog);
                var preview = Chart((DependencyObject)dialog.FindName("viewExpenseButton"));
                Assert.Equal(5, Bars(preview).Length);

                ((Button)dialog.FindName("addExpenseButton")).RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
                WpfApp.DoEvents();
                dialog.UpdateLayout();

                Assert.Equal(6, Bars(preview).Length);
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-chart / Open and close the chart window")]
        [Trait("Layer", "window")]
        public void OpenAndCloseTheChartWindow()
        {
            WpfApp.Run(() =>
            {
                // Pressing "View Chart" calls Show(), which tests must not do, so the window is built directly.
                Seed.Reset();
                var window = new ViewChartWindow();
                var host = ExpenseLineItemsTests.LayOut(window);

                Assert.Equal("ViewChartWindow", window.Title);
                Assert.Equal(300, window.Width);
                Assert.Equal(300, window.Height);
                Assert.Equal(5, Bars(Chart(host)).Length);
                var texts = ExpenseLineItemsTests.VisualDescendants<TextBlock>(host).Select(t => t.Text.Trim()).ToList();
                Assert.Contains("Total Expenses ($):", texts);
                Assert.Contains(Seed.Total.ToString(), texts);

                var close = ExpenseLineItemsTests.VisualDescendants<Button>(host).Single();
                // Esc is wired through IsCancel; a real key press needs a shown window, so only the wiring is checked.
                Assert.True(close.IsCancel);

                var closed = false;
                window.Closed += (_, _) => closed = true;
                close.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
                Assert.True(closed);
            });
        }

        [Fact(DisplayName = "expense-chart / Cost change updates the bar")]
        [Trait("Layer", "window")]
        public void CostChangeUpdatesTheBar()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = new CreateExpenseReportDialogBox();
                ExpenseLineItemsTests.LayOut(dialog);
                var window = new ViewChartWindow();
                var host = ExpenseLineItemsTests.LayOut(window);
                var chart = Chart(host);
                var before = Bars(chart).Single(b => b.Label == "Taxi");
                Assert.Equal(70, before.Height);

                // Type 20 into the dialog's Cost cell for "Taxi" and commit the edit.
                var grid = (DataGrid)dialog.FindName("expenseDataGrid1");
                var editor = ExpenseLineItemsTests.BeginEdit(grid, report.LineItems.Single(i => i.Description == "Taxi"), "Cost");
                editor.Text = "20";
                Assert.True(grid.CommitEdit(DataGridEditingUnit.Row, true));
                WpfApp.DoEvents();
                host.UpdateLayout();

                var after = Bars(chart).Single(b => b.Label == "Taxi");
                Assert.True(after.Height < before.Height);
                Assert.Equal(20, after.Height);
                Assert.Equal("20", after.CostLabel);
                window.Close();
                dialog.Close();
            });
        }

        // ---- helpers ----

        private sealed record Bar(string Label, string CostLabel, double Height);

        private static ItemsControl Chart(DependencyObject root) =>
            ExpenseLineItemsTests.VisualDescendants<ItemsControl>(root).First(c => c.ItemTemplate != null && c is not DataGrid);

        private static Bar[] Bars(ItemsControl chart)
        {
            chart.UpdateLayout();
            return chart.Items.Cast<object>()
                .Select(item => (ContentPresenter)chart.ItemContainerGenerator.ContainerFromItem(item))
                .Select(container =>
                {
                    Assert.NotNull(container);
                    var label = ExpenseLineItemsTests.VisualDescendants<Viewbox>(container)
                        .SelectMany(ExpenseLineItemsTests.VisualDescendants<TextBlock>).Single().Text;
                    var cost = ExpenseLineItemsTests.VisualDescendants<TextBlock>(container)
                        .Single(t => t.Style == (Style)Application.Current.FindResource("ExpenseRowCost")).Text;
                    var height = ExpenseLineItemsTests.VisualDescendants<Rectangle>(container)
                        .Single(r => r.Style == (Style)Application.Current.FindResource("BarsInExpenseChart")).ActualHeight;
                    return new Bar(label, cost, height);
                })
                .ToArray();
        }
    }
}
