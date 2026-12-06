using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Xml;
using ExpenseItDemo;
using ExpenseItDemo.Tests.Harness;
using Xunit;
using WpfValidation = System.Windows.Controls.Validation;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     Characterization tests for the employee-profile spec. "Red error border" is checked as
    ///     Validation.GetHasError == true, because the window is never rendered.
    /// </summary>
    [Collection(WpfCollection.Name)]
    public class EmployeeProfileTests
    {
        [Fact(DisplayName = "employee-profile / Initial profile values")]
        [Trait("Layer", "window")]
        public void InitialProfileValues()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                try
                {
                    Assert.Equal("Someone@example.com", TextBox(window, "emailTextBox").Text);
                    Assert.Equal("57304", TextBox(window, "employeeNumberTextBox").Text);

                    var combo = CostCenterCombo(window);
                    var selected = WaitFor(() => combo.SelectedItem as XmlElement);
                    Assert.NotNull(selected);
                    Assert.Equal("Sales", selected.GetAttribute("Name"));
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Valid email updates the report")]
        [Trait("Layer", "window")]
        public void ValidEmailUpdatesTheReport()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var window = new MainWindow();
                try
                {
                    var email = TextBox(window, "emailTextBox");
                    email.Text = "jane@contoso.com";
                    WpfApp.DoEvents();

                    Assert.False(WpfValidation.GetHasError(email));
                    Assert.Equal("jane@contoso.com", report.Alias);
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Invalid email is not committed")]
        [Trait("Layer", "window")]
        public void InvalidEmailIsNotCommitted()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var window = new MainWindow();
                try
                {
                    Assert.Equal("Someone@example.com", report.Alias);
                    var email = TextBox(window, "emailTextBox");
                    email.Text = "not-an-email";
                    WpfApp.DoEvents();

                    Assert.True(WpfValidation.GetHasError(email));
                    Assert.Equal("Someone@example.com", report.Alias);
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Five-digit number accepted")]
        [Trait("Layer", "window")]
        public void FiveDigitNumberAccepted()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var window = new MainWindow();
                try
                {
                    var number = TextBox(window, "employeeNumberTextBox");
                    number.Text = "12345";
                    WpfApp.DoEvents();

                    Assert.False(WpfValidation.GetHasError(number));
                    Assert.Equal("12345", report.EmployeeNumber);
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Wrong length rejected")]
        [Trait("Layer", "window")]
        public void WrongLengthRejected()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var window = new MainWindow();
                try
                {
                    var number = TextBox(window, "employeeNumberTextBox");
                    number.Text = "123";
                    WpfApp.DoEvents();

                    Assert.True(WpfValidation.GetHasError(number));
                    Assert.Equal("Number must be 5 digits long.", AutomationProperties.GetHelpText(number));
                    Assert.Equal("57304", report.EmployeeNumber);
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Choose a cost center")]
        [Trait("Layer", "window")]
        public void ChooseACostCenter()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var window = new MainWindow();
                try
                {
                    SelectCostCenter(window, "Marketing");
                    Assert.Equal("4034", report.CostCenter);
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Hover over an invalid email")]
        [Trait("Layer", "window")]
        [Trait("Gap", "true")]
        public void HoverOverAnInvalidEmail()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                try
                {
                    var email = TextBox(window, "emailTextBox");
                    email.Text = "jane.doe";
                    WpfApp.DoEvents();

                    Assert.True(WpfValidation.GetHasError(email));
                    var message = WpfValidation.GetErrors(email).Single().ErrorContent;
                    Assert.Equal("jane.doe is not a valid email address.", message);

                    // The local ToolTip wins over the style trigger, so the hint stays and the message is hidden.
                    Assert.Equal("Enter email.", email.ToolTip);
                    Assert.NotEqual(message, email.ToolTip);
                }
                finally
                {
                    window.Close();
                }
            });
        }

        [Fact(DisplayName = "employee-profile / Profile values carried into the dialog")]
        [Trait("Layer", "window")]
        public void ProfileValuesCarriedIntoTheDialog()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                CreateExpenseReportDialogBox dialog = null;
                try
                {
                    TextBox(window, "emailTextBox").Text = "jane@contoso.com";
                    SelectCostCenter(window, "Marketing");

                    dialog = new CreateExpenseReportDialogBox();
                    WpfApp.DoEvents();

                    var alias = TextBox(dialog, "aliasTextBox");
                    var costCenter = TextBox(dialog, "costCenterTextBox");
                    var employeeNumber = TextBox(dialog, "employeeNumberTextBox");
                    Assert.Equal("jane@contoso.com", alias.Text);
                    Assert.Equal("4034", costCenter.Text);
                    Assert.True(alias.IsReadOnly);
                    Assert.True(costCenter.IsReadOnly);
                    Assert.True(employeeNumber.IsReadOnly);
                }
                finally
                {
                    dialog?.Close();
                    window.Close();
                }
            });
        }

        private static void SelectCostCenter(MainWindow window, string name)
        {
            var combo = CostCenterCombo(window);
            var item = WaitFor(() => combo.Items.OfType<XmlElement>().FirstOrDefault(e => e.GetAttribute("Name") == name));
            Assert.NotNull(item);
            combo.SelectedItem = item;
            WpfApp.DoEvents();
        }

        private static TextBox TextBox(FrameworkElement root, string name)
        {
            return Assert.IsType<TextBox>(root.FindName(name));
        }

        private static ComboBox CostCenterCombo(MainWindow window)
        {
            return Assert.IsType<ComboBox>(window.FindName("costCenterTextBox"));
        }

        /// <summary>XmlDataProvider can load asynchronously, so pump the dispatcher until a value appears.</summary>
        private static T WaitFor<T>(System.Func<T> probe) where T : class
        {
            var watch = Stopwatch.StartNew();
            T value;
            do
            {
                WpfApp.DoEvents();
                value = probe();
            } while (value == null && watch.ElapsedMilliseconds < 5000);

            return value;
        }
    }
}
