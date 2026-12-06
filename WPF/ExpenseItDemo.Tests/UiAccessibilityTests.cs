using System.Collections.Generic;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     Characterization tests for the ui-accessibility spec. Automation names and help text are read through
    ///     automation peers of an unshown window. Access keys, real keyboard focus, hover and high contrast are manual.
    /// </summary>
    [Collection(WpfCollection.Name)]
    public class UiAccessibilityTests
    {
        [Fact(DisplayName = "ui-accessibility / Screen reader reads the email field")]
        [Trait("Layer", "window")]
        public void ScreenReaderReadsTheEmailField()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var email = (TextBox)window.FindName("emailTextBox");

                var peer = UIElementAutomationPeer.CreatePeerForElement(email);
                Assert.Equal("Email", peer.GetName());
                window.Close();
            });
        }

        // The drop-down is never opened (that would show a popup). Containers are generated and prepared through the
        // ComboBox's own ItemContainerGenerator, which applies its ItemContainerStyle as the drop-down would.
        [Fact(DisplayName = "ui-accessibility / Cost center items are named")]
        [Trait("Layer", "window")]
        public void CostCenterItemsAreNamed()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var combo = (ComboBox)window.FindName("costCenterTextBox");
                WpfApp.DoEvents();
                Assert.Equal(4, combo.Items.Count);

                var names = new List<string>();
                IItemContainerGenerator generator = combo.ItemContainerGenerator;
                using (generator.StartAt(new GeneratorPosition(-1, 0), GeneratorDirection.Forward, true))
                {
                    for (var i = 0; i < combo.Items.Count; i++)
                    {
                        var container = (ComboBoxItem)generator.GenerateNext(out _);
                        generator.PrepareItemContainer(container);
                        WpfApp.DoEvents();
                        names.Add(UIElementAutomationPeer.CreatePeerForElement(container).GetName());
                    }
                }

                Assert.Equal(new[] { "Sales", "Marketing", "Human Resources", "Research and Development" }, names);
                window.Close();
            });
        }

        [Fact(DisplayName = "ui-accessibility / Invalid employee number")]
        [Trait("Layer", "window")]
        public void InvalidEmployeeNumber()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var number = (TextBox)window.FindName("employeeNumberTextBox");

                number.Text = "123";
                WpfApp.DoEvents();

                Assert.True(System.Windows.Controls.Validation.GetHasError(number));
                Assert.Equal("Number must be 5 digits long.", AutomationProperties.GetHelpText(number));
                Assert.Equal("Number must be 5 digits long.",
                    UIElementAutomationPeer.CreatePeerForElement(number).GetHelpText());
                window.Close();
            });
        }

        // Partial: no real hover. Checks the tooltip content declared on the button.
        [Fact(DisplayName = "ui-accessibility / Hover over the create button")]
        [Trait("Layer", "window")]
        public void HoverOverTheCreateButton()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                var button = (Button)window.FindName("createExpenseReportButton");

                var tip = Assert.IsType<TextBlock>(button.ToolTip);
                Assert.Equal("Opens a dialog for creating expense report", tip.Text);
                window.Close();
            });
        }
    }
}
