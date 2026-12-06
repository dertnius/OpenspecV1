using ExpenseItDemo.UiTests.Harness;
using Xunit;

namespace ExpenseItDemo.UiTests
{
    /// <summary>
    ///     UI test for the one input-validation scenario that has a screen. The rule scenarios have no UI and stay
    ///     in the model layer of the headless suite.
    /// </summary>
    [Collection(UiCollection.Name)]
    public class InputValidationUiTests
    {
        [Fact(DisplayName = "input-validation / Employee number uses fixed length")]
        [Trait("Layer", "ui")]
        public void EmployeeNumberUsesFixedLength() => Ui.Run(app =>
        {
            app.SetText(app.EmployeeNumber(), "999999");
            app.Shot("six digits marked invalid");
            Assert.Equal("Number must be 5 digits long.", Screens.HelpText(app.EmployeeNumber()));
        });
    }
}
