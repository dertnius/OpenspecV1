using ExpenseIt.Web.Data;
using ExpenseIt.Web.Model;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace ExpenseIt.Web.Tests.Unit;

/// <summary>
///     The service registration behind "Shared in-memory expense data". The scenarios themselves run in the browser
///     once a screen shows report data; these tests pin the registration they depend on.
/// </summary>
[Trait("Layer", "unit")]
public sealed class SessionServicesTests
{
    [Fact]
    public void Each_scope_gets_its_own_report()
    {
        using var provider = new ServiceCollection().AddExpenseItSession().BuildServiceProvider();
        using var first = provider.CreateScope();
        using var second = provider.CreateScope();

        var a = first.ServiceProvider.GetRequiredService<ExpenseReport>();
        a.Alias = "jane@contoso.com";
        var b = second.ServiceProvider.GetRequiredService<ExpenseReport>();

        Assert.NotSame(a, b);
        Assert.Same(a, first.ServiceProvider.GetRequiredService<ExpenseReport>());
        Assert.Equal("Someone@example.com", b.Alias);
    }

    [Fact]
    public void A_new_report_holds_the_seed_data()
    {
        var report = SeedData.CreateReport();

        Assert.Equal("Someone@example.com", report.Alias);
        Assert.Equal("57304", report.EmployeeNumber);
        Assert.Equal("4032", report.CostCenter);
        Assert.Equal(
            new[] { ("Meal", "Mexican Lunch", 12), ("Meal", "Italian Dinner", 45), ("Education", "Developer Conference", 90), ("Travel", "Taxi", 70), ("Travel", "Hotel", 60) },
            report.LineItems.Select(i => (i.Type, i.Description, i.Cost)));
        Assert.Equal(277, report.TotalExpenses);
    }
}
