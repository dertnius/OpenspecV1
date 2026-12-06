using System.Linq;
using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.Definitions;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>UI tests for the expense-line-items spec, in the real modal Create Expense Report dialog.</summary>
    [Collection(UiCollection.Name)]
    public class ExpenseLineItemsUiTests
    {
        public static readonly string[][] Seed =
        {
            new[] { "Meal", "Mexican Lunch", "12" },
            new[] { "Meal", "Italian Dinner", "45" },
            new[] { "Education", "Developer Conference", "90" },
            new[] { "Travel", "Taxi", "70" },
            new[] { "Travel", "Hotel", "60" },
        };

        [Fact(DisplayName = "expense-line-items / Line item holds three fields")]
        [Trait("Layer", "ui")]
        public void LineItemHoldsThreeFields() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Shot("first row of the grid");
            Assert.Equal(new[] { "Meal", "Mexican Lunch", "12" }, app.GridRows(dialog)[0]);
        });

        [Fact(DisplayName = "expense-line-items / Initial grid contents")]
        [Trait("Layer", "ui")]
        public void InitialGridContents() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Shot("seed line items");
            Assert.Equal(Seed, app.GridRows(dialog));
        });

        [Fact(DisplayName = "expense-line-items / Grid columns")]
        [Trait("Layer", "ui")]
        public void GridColumns() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Shot("grid columns");
            var grid = app.ExpenseGrid(dialog);
            Assert.Equal(new[] { "Expense type", "Description", "Cost" }, grid.Header.Columns.Select(c => c.Text).ToArray());
            // No blank placeholder row: exactly the five seed rows, all filled.
            Assert.Equal(5, grid.RowCount);
            Assert.All(app.GridRows(dialog), row => Assert.DoesNotContain(string.Empty, row));
        });

        [Fact(DisplayName = "expense-line-items / Add a new expense row")]
        [Trait("Layer", "ui")]
        public void AddANewExpenseRow() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            Assert.Equal(5, app.GridRows(dialog).Count);
            app.AddExpense(dialog).Click();
            app.Shot("new row added and focused");

            var rows = app.GridRows(dialog);
            Assert.Equal(6, rows.Count);
            Assert.Equal(new[] { "(Expense type)", "(Description)", "0" }, rows[5]);

            var last = app.ExpenseGrid(dialog).Rows.Last();
            Assert.True(last.Patterns.SelectionItem.Pattern.IsSelected.Value, "The new row is not selected.");
            Assert.True(app.HasFocusWithin(last.Cells[0]), "Keyboard focus is not in the new row's Expense type cell.");
        });

        [Fact(DisplayName = "expense-line-items / Edit a description")]
        [Trait("Layer", "ui")]
        public void EditADescription() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.EditCell(app.Cell(dialog, "Taxi", 1), "Airport taxi", commit: false);
            app.Shot("editing the description");
            app.Press(VirtualKeyShort.ENTER);
            app.Shot("description committed");

            var rows = app.GridRows(dialog);
            Assert.Contains(rows, r => r[1] == "Airport taxi" && r[2] == "70");
            Assert.DoesNotContain(rows, r => r[1] == "Taxi");
        });

        [Fact(DisplayName = "expense-line-items / Non-numeric cost is rejected")]
        [Trait("Layer", "ui")]
        public void NonNumericCostIsRejected() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            var cost = app.Cell(dialog, "Taxi", 2);
            app.EditCell(cost, "abc", commit: false);
            app.Press(VirtualKeyShort.ENTER);
            app.Shot("abc in a cost cell marked invalid");

            // Invalid: the grid refuses to commit, so the cell stays in edit mode with "abc".
            var editor = cost.FindFirstDescendant(cf => cf.ByControlType(ControlType.Edit));
            Assert.NotNull(editor);
            Assert.Equal("abc", Screens.TextOf(editor));
            // The line item's cost is unchanged: the total still counts Taxi at 70.
            Assert.Equal("277", app.Total(dialog));
        });

        [Fact(DisplayName = "expense-line-items / Delete a row")]
        [Trait("Layer", "ui")]
        public void DeleteARow() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.Cell(dialog, "Taxi", 0).Click();
            app.Shot("taxi row selected");
            Assert.Equal(5, app.GridRows(dialog).Count);

            app.Press(VirtualKeyShort.DELETE);
            app.Shot("taxi row deleted");
            var rows = app.GridRows(dialog);
            Assert.Equal(4, rows.Count);
            Assert.DoesNotContain(rows, r => r[1] == "Taxi");
        });

        // The last THEN ("the report's line items keep their original order") is not visible in the UI: grid and
        // charts share the sorted view. The window test asserts it on the model.
        [Fact(DisplayName = "expense-line-items / Sort by cost")]
        [Trait("Layer", "ui")]
        public void SortByCost() => Ui.Run(app =>
        {
            var dialog = app.OpenDialog();
            app.ExpenseGrid(dialog).Header.Columns.Single(c => c.Text == "Cost").Click();
            app.Shot("grid sorted by cost");

            Assert.Equal(new[] { "12", "45", "60", "70", "90" }, app.GridRows(dialog).Select(r => r[2]).ToArray());
            Assert.Equal(new[] { "Mexican Lunch", "Italian Dinner", "Hotel", "Taxi", "Developer Conference" },
                app.ChartBars(app.ViewChart(dialog)).Select(b => b.Description).ToArray());
        });
    }
}
