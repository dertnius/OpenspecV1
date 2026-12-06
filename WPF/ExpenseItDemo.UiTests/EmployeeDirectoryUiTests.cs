using System.Collections.Generic;
using System.Linq;
using ExpenseItDemo.UiTests.Harness;
using FlaUI.Core.WindowsAPI;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>UI tests for the employee-directory spec, against the real ExpenseIt9.exe.</summary>
    [Collection(UiCollection.Name)]
    public class EmployeeDirectoryUiTests
    {
        private static readonly string[] Fte = { "Terry Adams", "Claire O'Donnell", "Palle Peterson" };

        [Fact(DisplayName = "employee-directory / Directory contents")]
        [Trait("Layer", "ui")]
        public void DirectoryContents() => Ui.Run(app =>
        {
            var seen = new Dictionary<string, string[]>();
            foreach (var type in new[] { "FTE", "CSG", "Vendor" })
            {
                app.EmployeeType(type).Click();
                app.Settle();
                app.Shot($"{type} employees");
                seen[type] = app.Employees();
            }

            Assert.Equal(Fte, seen["FTE"]);
            Assert.Equal(new[] { "Amy E. Alberts" }, seen["CSG"]);
            Assert.Equal(new[] { "Stefan Hesse" }, seen["Vendor"]);
            Assert.Equal(5, seen.Values.Sum(v => v.Length));
        });

        [Fact(DisplayName = "employee-directory / Filter by CSG")]
        [Trait("Layer", "ui")]
        public void FilterByCsg() => Ui.Run(app =>
        {
            app.EmployeeType("CSG").Click();
            app.Shot("csg selected");
            Assert.True(app.EmployeeType("CSG").IsChecked);
            Assert.Equal(new[] { "Amy E. Alberts" }, app.Employees());
        });

        [Fact(DisplayName = "employee-directory / Filter by Vendor")]
        [Trait("Layer", "ui")]
        public void FilterByVendor() => Ui.Run(app =>
        {
            app.EmployeeType("Vendor").Click();
            app.Shot("vendor selected");
            Assert.True(app.EmployeeType("Vendor").IsChecked);
            Assert.Equal(new[] { "Stefan Hesse" }, app.Employees());
        });

        [Fact(DisplayName = "employee-directory / Initial filter")]
        [Trait("Layer", "ui")]
        public void InitialFilter() => Ui.Run(app =>
        {
            app.Shot("main window after start");
            Assert.True(app.EmployeeType("FTE").IsChecked);
            Assert.False(app.EmployeeType("CSG").IsChecked);
            Assert.False(app.EmployeeType("Vendor").IsChecked);
            Assert.Equal(Fte, app.Employees());
        });

        [Fact(DisplayName = "employee-directory / Arrow keys change the filter")]
        [Trait("Layer", "ui")]
        public void ArrowKeysChangeTheFilter() => Ui.Run(app =>
        {
            app.EmployeeType("FTE").Click();
            Assert.True(app.HasFocusWithin(app.EmployeeType("FTE")), "FTE does not have keyboard focus.");
            app.Shot("fte has focus");

            app.Press(VirtualKeyShort.RIGHT);
            app.Shot("after right arrow");
            Assert.True(app.EmployeeType("CSG").IsChecked);
            Assert.Equal(new[] { "Amy E. Alberts" }, app.Employees());
        });

        [Fact(DisplayName = "employee-directory / Select an employee")]
        [Trait("Layer", "ui")]
        public void SelectAnEmployee() => Ui.Run(app =>
        {
            Assert.Equal("57304", Screens.TextOf(app.EmployeeNumber()));
            app.ByName(app.EmployeeList(), "Claire O'Donnell", FlaUI.Core.Definitions.ControlType.ListItem).Click();
            app.Shot("claire selected");

            Assert.Equal("57304", Screens.TextOf(app.EmployeeNumber()));
            var dialog = app.OpenDialog();
            app.Shot("report keeps its employee number");
            Assert.Equal("57304", Screens.TextOf(app.ById(dialog, "employeeNumberTextBox")));
        });
    }
}
