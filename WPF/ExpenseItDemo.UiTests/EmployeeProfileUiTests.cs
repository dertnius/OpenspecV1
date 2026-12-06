using ExpenseItDemo.UiTests.Harness;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>
    ///     UI tests for the employee-profile spec, against the real ExpenseIt9.exe.
    ///     The report's values are read where a user sees them: the read-only fields of the Create Expense Report
    ///     dialog, which shows the shared report.
    /// </summary>
    [Collection(UiCollection.Name)]
    public class EmployeeProfileUiTests
    {
        [Fact(DisplayName = "employee-profile / Initial profile values")]
        [Trait("Layer", "ui")]
        public void InitialProfileValues() => Ui.Run(app =>
        {
            app.Shot("main window after start");
            Assert.Equal("Someone@example.com", Screens.TextOf(app.Email()));
            Assert.Equal("57304", Screens.TextOf(app.EmployeeNumber()));
            Assert.Equal("Sales", app.SelectedCostCenter());
        });

        [Fact(DisplayName = "employee-profile / Valid email updates the report")]
        [Trait("Layer", "ui")]
        public void ValidEmailUpdatesTheReport() => Ui.Run(app =>
        {
            app.SetText(app.Email(), "jane@contoso.com");
            app.Shot("valid email typed");
            Assert.Equal(string.Empty, ValidationError(app.Email()));

            var dialog = app.OpenDialog();
            app.Shot("report alias");
            Assert.Equal("jane@contoso.com", Screens.TextOf(app.ById(dialog, "aliasTextBox")));
        });

        [Fact(DisplayName = "employee-profile / Invalid email is not committed")]
        [Trait("Layer", "ui")]
        public void InvalidEmailIsNotCommitted() => Ui.Run(app =>
        {
            app.SetText(app.Email(), "not-an-email");
            app.Shot("invalid email with red outline");
            Assert.Equal("not-an-email is not a valid email address.", ValidationError(app.Email()));

            var dialog = app.OpenDialog();
            app.Shot("report keeps the last valid alias");
            Assert.Equal("Someone@example.com", Screens.TextOf(app.ById(dialog, "aliasTextBox")));
        });

        [Fact(DisplayName = "employee-profile / Five-digit number accepted")]
        [Trait("Layer", "ui")]
        public void FiveDigitNumberAccepted() => Ui.Run(app =>
        {
            app.SetText(app.EmployeeNumber(), "12345");
            app.Shot("five digits typed");
            Assert.Equal(string.Empty, ValidationError(app.EmployeeNumber()));

            var dialog = app.OpenDialog();
            app.Shot("report employee number");
            Assert.Equal("12345", Screens.TextOf(app.ById(dialog, "employeeNumberTextBox")));
        });

        [Fact(DisplayName = "employee-profile / Wrong length rejected")]
        [Trait("Layer", "ui")]
        public void WrongLengthRejected() => Ui.Run(app =>
        {
            app.SetText(app.EmployeeNumber(), "123");
            app.Shot("three digits with red outline");
            Assert.Equal("Number must be 5 digits long.", Screens.HelpText(app.EmployeeNumber()));

            var dialog = app.OpenDialog();
            app.Shot("report employee number unchanged");
            Assert.Equal("57304", Screens.TextOf(app.ById(dialog, "employeeNumberTextBox")));
        });

        [Fact(DisplayName = "employee-profile / Choose a cost center")]
        [Trait("Layer", "ui")]
        public void ChooseACostCenter() => Ui.Run(app =>
        {
            app.CostCenter().Click();
            app.Shot("cost center list open");
            app.CostCenter().Collapse();
            app.ChooseCostCenter("Marketing");
            app.Shot("marketing chosen");
            Assert.Equal("Marketing", app.SelectedCostCenter());

            var dialog = app.OpenDialog();
            app.Shot("report cost center");
            Assert.Equal("4034", Screens.TextOf(app.ById(dialog, "costCenterTextBox")));
        });

        [Fact(DisplayName = "employee-profile / Hover over an invalid email")]
        [Trait("Layer", "ui")]
        public void HoverOverAnInvalidEmail() => Ui.Run(app =>
        {
            app.SetText(app.Email(), "jane.doe");
            Assert.Equal("jane.doe is not a valid email address.", ValidationError(app.Email()));

            var tip = app.Hover(app.Email());
            app.Shot("tooltip over the invalid email");
            Assert.Equal("Enter email.", tip);
        });

        [Fact(DisplayName = "employee-profile / Profile values carried into the dialog")]
        [Trait("Layer", "ui")]
        public void ProfileValuesCarriedIntoTheDialog() => Ui.Run(app =>
        {
            app.SetText(app.Email(), "jane@contoso.com");
            app.ChooseCostCenter("Marketing");
            app.Shot("profile changed");

            var dialog = app.OpenDialog();
            app.Shot("dialog shows the profile");
            var alias = app.ById(dialog, "aliasTextBox");
            var costCenter = app.ById(dialog, "costCenterTextBox");
            Assert.Equal("jane@contoso.com", Screens.TextOf(alias));
            Assert.Equal("4034", Screens.TextOf(costCenter));
            Assert.True(alias.Patterns.Value.Pattern.IsReadOnly.Value, "Email Alias can be edited.");
            Assert.True(costCenter.Patterns.Value.Pattern.IsReadOnly.Value, "Cost Center can be edited.");
            Assert.True(app.ById(dialog, "employeeNumberTextBox").Patterns.Value.Pattern.IsReadOnly.Value, "Employee Number can be edited.");
        });

        /// <summary>
        ///     The validation message of a main-window field, or "" when it is valid. The field's help text is its
        ///     tooltip hint while valid and the validation message while invalid (see ui-accessibility).
        /// </summary>
        private static string ValidationError(FlaUI.Core.AutomationElements.AutomationElement field)
        {
            var help = Screens.HelpText(field);
            return help.EndsWith("is not a valid email address.") || help.StartsWith("Number must") || help.EndsWith("is not a number.")
                ? help
                : string.Empty;
        }
    }
}
