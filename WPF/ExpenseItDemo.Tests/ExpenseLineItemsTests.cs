using System.Collections.Generic;
using System.Windows.Data;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>Characterization tests for the <c>expense-line-items</c> spec.</summary>
    [Collection(WpfCollection.Name)]
    public class ExpenseLineItemsTests
    {
        [Fact(DisplayName = "expense-line-items / Line item holds three fields")]
        [Trait("Layer", "window")]
        public void LineItemHoldsThreeFields()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                report.LineItems.Clear();
                report.LineItems.Add(new LineItem { Type = "Meal", Description = "Mexican Lunch", Cost = 12 });

                var dialog = OpenLaidOut();
                var grid = Grid(dialog);

                Assert.Equal(new[] { "Meal", "Mexican Lunch", "12" }, RowTexts(grid, 0));
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Initial grid contents")]
        [Trait("Layer", "window")]
        public void InitialGridContents()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);

                Assert.Equal(Seed.LineItems.Length, grid.Items.Count);
                for (var i = 0; i < Seed.LineItems.Length; i++)
                {
                    var (type, description, cost) = Seed.LineItems[i];
                    Assert.Equal(new[] { type, description, cost.ToString() }, RowTexts(grid, i));
                }

                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Grid columns")]
        [Trait("Layer", "window")]
        public void GridColumns()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);

                Assert.Equal(new[] { "Expense type", "Description", "Cost" },
                    grid.Columns.OrderBy(c => c.DisplayIndex).Select(c => c.Header as string));
                Assert.False(grid.CanUserAddRows);
                Assert.Equal(Seed.LineItems.Length, grid.Items.Count);
                Assert.DoesNotContain(CollectionView.NewItemPlaceholder, grid.Items.Cast<object>());
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Add a new expense row")]
        [Trait("Layer", "window")]
        public void AddANewExpenseRow()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);
                var addButton = (Button)dialog.FindName("addExpenseButton");

                addButton.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
                WpfApp.DoEvents();
                dialog.UpdateLayout();

                Assert.Equal(6, report.LineItems.Count);
                Assert.Equal(new[] { "(Expense type)", "(Description)", "0" }, RowTexts(grid, 5));
                Assert.Same(report.LineItems[5], grid.SelectedItem);
                Assert.Same(report.LineItems[5], grid.CurrentCell.Item);
                Assert.Equal("Expense type", grid.CurrentCell.Column.Header);
                // Real keyboard focus can't be taken by an unshown window, so focus itself is not asserted.
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Edit a description")]
        [Trait("Layer", "window")]
        public void EditADescription()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);
                var taxi = report.LineItems.Single(i => i.Description == "Taxi");

                var editor = BeginEdit(grid, taxi, "Description");
                editor.Text = "Airport taxi";
                Assert.True(grid.CommitEdit(DataGridEditingUnit.Row, true));

                Assert.Equal("Airport taxi", taxi.Description);
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Non-numeric cost is rejected")]
        [Trait("Layer", "window")]
        public void NonNumericCostIsRejected()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);
                var taxi = report.LineItems.Single(i => i.Description == "Taxi");

                var editor = BeginEdit(grid, taxi, "Cost");
                editor.Text = "abc";
                WpfApp.DoEvents();

                Assert.True(System.Windows.Controls.Validation.GetHasError(editor));
                Assert.Equal(70, taxi.Cost);

                grid.CancelEdit(DataGridEditingUnit.Row);
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Delete a row")]
        [Trait("Layer", "window")]
        public void DeleteARow()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);
                var taxi = report.LineItems.Single(i => i.Description == "Taxi");

                grid.SelectedItem = taxi;
                Assert.False(IsEditing(grid));

                // The Delete key reaches the grid as ApplicationCommands.Delete (DataGrid.DeleteCommand) through its
                // KeyGesture binding. Without a shown window there is no keyboard input, so run the command directly.
                Assert.True(DataGrid.DeleteCommand.CanExecute(null, grid));
                DataGrid.DeleteCommand.Execute(null, grid);
                WpfApp.DoEvents();

                Assert.Equal(4, report.LineItems.Count);
                Assert.DoesNotContain(report.LineItems, i => i.Description == "Taxi");
                Assert.DoesNotContain(grid.Items.Cast<LineItem>(), i => i.Description == "Taxi");
                dialog.Close();
            });
        }

        [Fact(DisplayName = "expense-line-items / Sort by cost")]
        [Trait("Layer", "window")]
        public void SortByCost()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var dialog = OpenLaidOut();
                var grid = Grid(dialog);
                var preview = VisualDescendants<ItemsControl>(dialog.FindName("viewExpenseButton") as DependencyObject)
                    .Single(c => c is not DataGrid);
                var original = report.LineItems.Select(i => i.Description).ToArray();

                var costHeader = VisualDescendants<DataGridColumnHeader>(grid)
                    .Single(h => h.Column != null && (string)h.Column.Header == "Cost");
                // A header click ends in DataGridColumnHeader.OnClick, which sorts. Invoke it as the mouse would.
                typeof(ButtonBase).GetMethod("OnClick", BindingFlags.Instance | BindingFlags.NonPublic)!
                    .Invoke(costHeader, null);
                WpfApp.DoEvents();
                dialog.UpdateLayout();

                var gridCosts = grid.Items.Cast<LineItem>().Select(i => i.Cost).ToArray();
                Assert.Equal(gridCosts.OrderBy(c => c), gridCosts);
                Assert.Equal(original, report.LineItems.Select(i => i.Description));

                // The grid and both charts bind to the same LineItems instance and share its default CollectionView,
                // so sorting the grid also orders the preview and any chart window (spec: Grid column interaction).
                var sortedByCost = new[] { "Mexican Lunch", "Italian Dinner", "Hotel", "Taxi", "Developer Conference" };
                Assert.Equal(sortedByCost, grid.Items.Cast<LineItem>().Select(i => i.Description));
                Assert.Equal(sortedByCost, preview.Items.Cast<LineItem>().Select(i => i.Description));
                var chartWindow = new ViewChartWindow();
                var chartHost = LayOut(chartWindow);
                var chart = VisualDescendants<ItemsControl>(chartHost).First();
                Assert.Equal(sortedByCost, chart.Items.Cast<LineItem>().Select(i => i.Description));
                chartWindow.Close();
                dialog.Close();
            });
        }

        // ---- helpers ----

        private static CreateExpenseReportDialogBox OpenLaidOut()
        {
            var dialog = new CreateExpenseReportDialogBox();
            LayOut(dialog);
            return dialog;
        }

        /// <summary>
        ///     An unshown Window stays Collapsed, so WPF never lays it out. Move its content into a stand-alone root
        ///     (keeping the window's DataContext; names still resolve through window.FindName) and lay that out.
        /// </summary>
        internal static FrameworkElement LayOut(Window window)
        {
            var content = (UIElement)window.Content;
            window.Content = null;
            var host = new Border { Child = content, DataContext = window.DataContext };
            host.Measure(new Size(1000, 800));
            host.Arrange(new Rect(0, 0, 1000, 800));
            host.UpdateLayout();
            WpfApp.DoEvents();
            host.UpdateLayout();
            return host;
        }

        private static DataGrid Grid(Window dialog) => (DataGrid)dialog.FindName("expenseDataGrid1");

        private static bool IsEditing(DataGrid grid) =>
            VisualDescendants<DataGridCell>(grid).Any(c => c.IsEditing);

        private static string[] RowTexts(DataGrid grid, int index)
        {
            grid.UpdateLayout();
            var row = (DataGridRow)grid.ItemContainerGenerator.ContainerFromIndex(index);
            Assert.NotNull(row);
            return grid.Columns.OrderBy(c => c.DisplayIndex)
                .Select(c => ((TextBlock)c.GetCellContent(row)).Text)
                .ToArray();
        }

        internal static TextBox BeginEdit(DataGrid grid, LineItem item, string header)
        {
            var column = grid.Columns.Single(c => (string)c.Header == header);
            grid.ScrollIntoView(item, column);
            grid.UpdateLayout();
            grid.SelectedItem = item;
            grid.CurrentCell = new DataGridCellInfo(item, column);
            Assert.True(grid.BeginEdit());
            grid.UpdateLayout();
            var row = (DataGridRow)grid.ItemContainerGenerator.ContainerFromItem(item);
            return Assert.IsType<TextBox>(column.GetCellContent(row));
        }

        internal static IEnumerable<T> VisualDescendants<T>(DependencyObject root) where T : DependencyObject
        {
            if (root == null) yield break;
            for (var i = 0; i < VisualTreeHelper.GetChildrenCount(root); i++)
            {
                var child = VisualTreeHelper.GetChild(root, i);
                if (child is T match) yield return match;
                foreach (var nested in VisualDescendants<T>(child)) yield return nested;
            }
        }
    }
}
