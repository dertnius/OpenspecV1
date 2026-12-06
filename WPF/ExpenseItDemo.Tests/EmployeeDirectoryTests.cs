using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Input;
using System.Xml;
using ExpenseItDemo;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     Characterization tests for the employee-directory spec. The type filter lives in MainWindow's private
    ///     GotKeyboardFocus handler, which rewrites the XPath of the shared "Employees" XmlDataProvider.
    ///     That provider is an app resource Seed.Reset does not replace, so every test restores its XPath.
    /// </summary>
    [Collection(WpfCollection.Name)]
    public class EmployeeDirectoryTests
    {
        [Fact(DisplayName = "employee-directory / Directory contents")]
        [Trait("Layer", "window")]
        public void DirectoryContents()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                try
                {
                    var seen = new List<(string Name, string Type, string Number)>();
                    foreach (var radio in RadioButtons(window))
                    {
                        Focus(radio);
                        var type = (string)radio.Content;
                        // Wait for the exact count per type, so a late asynchronous result of an earlier query
                        // can't be mistaken for this one.
                        var expected = type == "FTE" ? 3 : 1;
                        var items = WaitForItems(window, list => list.Count == expected && list.All(e => e.GetAttribute("Type") == type));
                        Assert.All(items, e => Assert.Equal(type, e.GetAttribute("Type")));
                        seen.AddRange(items.Select(e => (e.GetAttribute("Name"), e.GetAttribute("Type"), e.GetAttribute("EmployeeNumber"))));
                    }

                    Assert.Equal(new[] { "FTE", "CSG", "Vendor" }, RadioButtons(window).Select(r => (string)r.Content));
                    Assert.Equal(new[]
                    {
                        ("Terry Adams", "FTE", "1"),
                        ("Claire O'Donnell", "FTE", "12345"),
                        ("Palle Peterson", "FTE", "5678"),
                        ("Amy E. Alberts", "CSG", "99222"),
                        ("Stefan Hesse", "Vendor", "-")
                    }, seen);
                }
                finally
                {
                    Cleanup(window);
                }
            });
        }

        [Fact(DisplayName = "employee-directory / Filter by CSG")]
        [Trait("Layer", "window")]
        public void FilterByCsg()
        {
            AssertFilter("CSG", "Amy E. Alberts");
        }

        [Fact(DisplayName = "employee-directory / Filter by Vendor")]
        [Trait("Layer", "window")]
        public void FilterByVendor()
        {
            AssertFilter("Vendor", "Stefan Hesse");
        }

        [Fact(DisplayName = "employee-directory / Initial filter")]
        [Trait("Layer", "window")]
        public void InitialFilter()
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                // Leave the provider on a different filter first, so the test proves the window resets it to FTE.
                var provider = EmployeesProvider();
                provider.XPath = "/Employees/Employee[@Type='Vendor']";
                provider.Refresh();
                WpfApp.DoEvents();

                var window = new MainWindow();
                try
                {
                    var radios = RadioButtons(window);
                    Assert.True(radios.Single(r => (string)r.Content == "FTE").IsChecked);
                    Assert.All(radios.Where(r => (string)r.Content != "FTE"), r => Assert.NotEqual(true, r.IsChecked));

                    var names = Names(WaitForItems(window, list => list.Count == 3));
                    Assert.Equal(new[] { "Terry Adams", "Claire O'Donnell", "Palle Peterson" }, names);
                }
                finally
                {
                    Cleanup(window);
                }
            });
        }

        [Fact(DisplayName = "employee-directory / Select an employee")]
        [Trait("Layer", "window")]
        public void SelectAnEmployee()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                var window = new MainWindow();
                try
                {
                    Assert.Equal("57304", report.EmployeeNumber);
                    var items = WaitForItems(window, list => list.Any(e => e.GetAttribute("Name") == "Claire O'Donnell"));
                    var claire = items.Single(e => e.GetAttribute("Name") == "Claire O'Donnell");

                    var listBox = EmployeeList(window);
                    listBox.SelectedItem = claire;
                    WpfApp.DoEvents();

                    Assert.Same(claire, listBox.SelectedItem);
                    Assert.Equal("57304", report.EmployeeNumber);
                    Assert.Equal(Seed.Alias, report.Alias);
                    Assert.Equal(Seed.CostCenter, report.CostCenter);
                }
                finally
                {
                    Cleanup(window);
                }
            });
        }

        private static void AssertFilter(string type, string expectedName)
        {
            WpfApp.Run(() =>
            {
                Seed.Reset();
                var window = new MainWindow();
                try
                {
                    // The window's startup query (FTE) is asynchronous. Let it finish first, or its late result
                    // can overwrite the filtered list and the test races.
                    WaitForItems(window, list => list.Count == 3 && list.All(e => e.GetAttribute("Type") == "FTE"));

                    var radios = RadioButtons(window);
                    var radio = radios.Single(r => (string)r.Content == type);
                    Focus(radio);

                    Assert.True(radio.IsChecked);
                    Assert.All(radios.Where(r => r != radio), r => Assert.NotEqual(true, r.IsChecked));
                    var names = Names(WaitForItems(window, list => list.Count == 1));
                    Assert.Equal(new[] { expectedName }, names);
                }
                finally
                {
                    Cleanup(window);
                }
            });
        }

        /// <summary>Raises GotKeyboardFocus on the radio button, as WPF does when it gets keyboard focus.</summary>
        private static void Focus(RadioButton radio)
        {
            radio.RaiseEvent(new KeyboardFocusChangedEventArgs(Keyboard.PrimaryDevice, Environment.TickCount, null, radio)
            {
                RoutedEvent = Keyboard.GotKeyboardFocusEvent
            });
            WpfApp.DoEvents();
        }

        private static List<RadioButton> RadioButtons(MainWindow window)
        {
            var group = (StackPanel)window.FindName("employeeTypeRadioButtonGroup");
            return group.Children.OfType<RadioButton>().ToList();
        }

        private static ListBox EmployeeList(DependencyObject root)
        {
            return LogicalDescendants(root).OfType<ListBox>()
                .Single(l => System.Windows.Automation.AutomationProperties.GetName(l) == "Employee Name");
        }

        private static IEnumerable<DependencyObject> LogicalDescendants(DependencyObject parent)
        {
            foreach (var child in LogicalTreeHelper.GetChildren(parent).OfType<DependencyObject>())
            {
                yield return child;
                foreach (var descendant in LogicalDescendants(child))
                {
                    yield return descendant;
                }
            }
        }

        /// <summary>XmlDataProvider can load asynchronously, so pump the dispatcher until the list settles.</summary>
        private static List<XmlElement> WaitForItems(MainWindow window, Func<List<XmlElement>, bool> ready)
        {
            var listBox = EmployeeList(window);
            var watch = Stopwatch.StartNew();
            List<XmlElement> items;
            do
            {
                WpfApp.DoEvents();
                items = listBox.Items.OfType<XmlElement>().ToList();
            } while ((items.Count == 0 || !ready(items)) && watch.ElapsedMilliseconds < 5000);

            return items;
        }

        private static string[] Names(IEnumerable<XmlElement> items)
        {
            return items.Select(e => e.GetAttribute("Name")).ToArray();
        }

        private static XmlDataProvider EmployeesProvider()
        {
            return (XmlDataProvider)Application.Current.FindResource("Employees");
        }

        private static void Cleanup(Window window)
        {
            window.Close();
            var provider = EmployeesProvider();
            provider.XPath = "/Employees/*";
            provider.Refresh();
            WpfApp.DoEvents();
        }
    }
}
