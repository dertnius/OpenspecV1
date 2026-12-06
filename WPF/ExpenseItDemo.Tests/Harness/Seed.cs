using System.Windows;
using ExpenseItDemo;

namespace ExpenseItDemo.Tests.Harness
{
    /// <summary>
    ///     Seed data from App.xaml. <see cref="Reset" /> replaces the shared <c>ExpenseData</c> resource with a fresh
    ///     report that holds the seed values, so tests can't leak changes into each other.
    ///     Windows read the resource when they are constructed, so call Reset before you construct a window.
    /// </summary>
    public static class Seed
    {
        public const string Alias = "Someone@example.com";
        public const string EmployeeNumber = "57304";
        public const string CostCenter = "4032";
        public const int Total = 277;

        public static readonly (string Type, string Description, int Cost)[] LineItems =
        {
            ("Meal", "Mexican Lunch", 12),
            ("Meal", "Italian Dinner", 45),
            ("Education", "Developer Conference", 90),
            ("Travel", "Taxi", 70),
            ("Travel", "Hotel", 60)
        };

        /// <summary>Call on the UI thread (inside <see cref="WpfApp.Run" />). Returns the new shared report.</summary>
        public static ExpenseReport Reset()
        {
            var report = new ExpenseReport
            {
                Alias = Alias,
                EmployeeNumber = EmployeeNumber,
                CostCenter = CostCenter
            };
            foreach (var (type, description, cost) in LineItems)
            {
                report.LineItems.Add(new LineItem { Type = type, Description = description, Cost = cost });
            }

            Application.Current.Resources["ExpenseData"] = report;
            return report;
        }

        /// <summary>The shared report the windows bind to. Call on the UI thread.</summary>
        public static ExpenseReport Current => (ExpenseReport)Application.Current.FindResource("ExpenseData");
    }
}
