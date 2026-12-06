using ExpenseIt.Web.Model;

namespace ExpenseIt.Web.Data;

/// <summary>The seed data of the WPF app's <c>App.xaml</c> resources, as C#.</summary>
public static class SeedData
{
    /// <summary>The cost centers the Cost Center selector offers, in order.</summary>
    public static IReadOnlyList<CostCenter> CostCenters { get; } =
    [
        new("4032", "Sales"),
        new("4034", "Marketing"),
        new("5061", "Human Resources"),
        new("5062", "Research and Development"),
    ];

    /// <summary>The employee types of the directory filter, in order.</summary>
    public static IReadOnlyList<string> EmployeeTypes { get; } = ["FTE", "CSG", "Vendor"];

    /// <summary>The employee directory, in order.</summary>
    public static IReadOnlyList<Employee> Employees { get; } =
    [
        new("Terry Adams", "FTE", "1"),
        new("Claire O'Donnell", "FTE", "12345"),
        new("Palle Peterson", "FTE", "5678"),
        new("Amy E. Alberts", "CSG", "99222"),
        new("Stefan Hesse", "Vendor", "-"),
    ];

    /// <summary>A new report with the seed profile and the five seed line items.</summary>
    public static ExpenseReport CreateReport()
    {
        var report = new ExpenseReport
        {
            Alias = "Someone@example.com",
            EmployeeNumber = "57304",
            CostCenter = "4032",
        };
        report.LineItems.Add(new LineItem { Type = "Meal", Description = "Mexican Lunch", Cost = 12 });
        report.LineItems.Add(new LineItem { Type = "Meal", Description = "Italian Dinner", Cost = 45 });
        report.LineItems.Add(new LineItem { Type = "Education", Description = "Developer Conference", Cost = 90 });
        report.LineItems.Add(new LineItem { Type = "Travel", Description = "Taxi", Cost = 70 });
        report.LineItems.Add(new LineItem { Type = "Travel", Description = "Hotel", Cost = 60 });
        return report;
    }
}
