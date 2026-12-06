using System.Globalization;
using System.Windows.Controls;
using ExpenseItDemo.Tests.Harness;
using ExpenseItDemo.Validation;
using Xunit;

namespace ExpenseItDemo.Tests
{
    [Collection(WpfCollection.Name)]
    public class InputValidationTests
    {
        private static ValidationResult Email(string value)
        {
            return new EmailValidationRule().Validate(value, CultureInfo.CurrentCulture);
        }

        private static ValidationResult Number(string value)
        {
            return new NumberValidationRule().Validate(value, CultureInfo.CurrentCulture);
        }

        private static ValidationResult FixedNumber(string value)
        {
            return new NumberValidationRule { IsFixedLength = true, Length = 5 }.Validate(value, CultureInfo.CurrentCulture);
        }

        [Fact(DisplayName = "input-validation / Single valid address")]
        [Trait("Layer", "model")]
        public void SingleValidAddress()
        {
            Assert.True(Email("jane.doe@contoso.com").IsValid);
        }

        [Fact(DisplayName = "input-validation / Address list")]
        [Trait("Layer", "model")]
        public void AddressList()
        {
            Assert.True(Email("a@contoso.com; b@contoso.com").IsValid);
        }

        [Fact(DisplayName = "input-validation / Surrounding text is accepted")]
        [Trait("Layer", "model")]
        public void SurroundingTextIsAccepted()
        {
            Assert.True(Email("mail me at jane@contoso.com please").IsValid);
        }

        [Fact(DisplayName = "input-validation / Invalid address")]
        [Trait("Layer", "model")]
        public void InvalidAddress()
        {
            var result = Email("jane.doe");
            Assert.False(result.IsValid);
            Assert.Equal("jane.doe is not a valid email address.", result.ErrorContent);
        }

        [Fact(DisplayName = "input-validation / Integer accepted")]
        [Trait("Layer", "model")]
        public void IntegerAccepted()
        {
            Assert.True(Number("45").IsValid);
        }

        [Fact(DisplayName = "input-validation / Negative integer accepted")]
        [Trait("Layer", "model")]
        public void NegativeIntegerAccepted()
        {
            Assert.True(Number("-10").IsValid);
        }

        [Fact(DisplayName = "input-validation / Non-number rejected")]
        [Trait("Layer", "model")]
        public void NonNumberRejected()
        {
            var result = Number("12.5");
            Assert.False(result.IsValid);
            Assert.Equal("12.5 is not a number.", result.ErrorContent);
        }

        [Fact(DisplayName = "input-validation / Wrong length")]
        [Trait("Layer", "model")]
        public void WrongLength()
        {
            var result = FixedNumber("1234");
            Assert.False(result.IsValid);
            Assert.Equal("Number must be 5 digits long.", result.ErrorContent);
        }

        [Fact(DisplayName = "input-validation / Sign counts toward the length")]
        [Trait("Layer", "model")]
        public void SignCountsTowardTheLength()
        {
            Assert.True(FixedNumber("-1234").IsValid);
        }

        [Fact(DisplayName = "input-validation / Correct length")]
        [Trait("Layer", "model")]
        public void CorrectLength()
        {
            Assert.True(FixedNumber("57304").IsValid);
        }

        [Fact(DisplayName = "input-validation / Employee number uses fixed length")]
        [Trait("Layer", "window")]
        public void EmployeeNumberUsesFixedLength()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                try
                {
                    var box = (TextBox)window.FindName("employeeNumberTextBox");
                    Assert.NotNull(box);

                    // The binding uses UpdateSourceTrigger=PropertyChanged, so setting Text runs the rules.
                    box.Text = "999999";
                    WpfApp.DoEvents();

                    Assert.True(System.Windows.Controls.Validation.GetHasError(box));
                    var errors = System.Windows.Controls.Validation.GetErrors(box);
                    Assert.Single(errors);
                    Assert.Equal("Number must be 5 digits long.", errors[0].ErrorContent);
                }
                finally
                {
                    window.Close();
                }
            });
        }
    }
}
