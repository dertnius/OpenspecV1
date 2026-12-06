using System.Windows;
using System.Windows.Data;
using ExpenseItDemo;
using Xunit;

namespace ExpenseItDemo.Tests.Harness
{
    [Collection(WpfCollection.Name)]
    public class HarnessSmokeTests
    {
        [Fact]
        public void App_resources_load_and_MainWindow_builds_without_showing()
        {
            WpfApp.Run(() =>
            {
                Assert.IsType<ExpenseReport>(Application.Current.FindResource("ExpenseData"));
                Assert.IsType<XmlDataProvider>(Application.Current.FindResource("Employees"));
                Assert.IsType<XmlDataProvider>(Application.Current.FindResource("CostCenters"));

                Seed.Reset();
                var window = new MainWindow();
                Assert.False(window.IsVisible);
                Assert.Same(Seed.Current, window.DataContext);
                window.Close();
            });
        }

        [Fact]
        public void Seed_reset_isolates_tests_A_mutates()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                Assert.Equal(Seed.Alias, report.Alias);
                Assert.Equal(5, report.LineItems.Count);
                report.Alias = "changed@contoso.com";
                report.LineItems.Add(new LineItem());
            });
        }

        [Fact]
        public void Seed_reset_isolates_tests_B_mutates()
        {
            WpfApp.Run(() =>
            {
                var report = Seed.Reset();
                Assert.Equal(Seed.Alias, report.Alias);
                Assert.Equal(5, report.LineItems.Count);
                Assert.Equal(Seed.Total, report.TotalExpenses);
                report.EmployeeNumber = "11111";
                report.LineItems.RemoveAt(0);
            });
        }
    }
}
