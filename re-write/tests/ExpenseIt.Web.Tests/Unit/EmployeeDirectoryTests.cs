using Bunit;
using ExpenseIt.Web.Components.Directory;
using ExpenseIt.Web.Data;
using ExpenseIt.Web.Model;
using Microsoft.Extensions.DependencyInjection;
using MudBlazor.Services;
using Xunit;

namespace ExpenseIt.Web.Tests.Unit;

/// <summary>employee-directory scenarios whose outcome is the report's value, which no screen shows.</summary>
[Trait("Layer", "unit")]
public sealed class EmployeeDirectoryTests : IAsyncLifetime
{
    private readonly ExpenseReport _report = SeedData.CreateReport();

    // MudBlazor registers services that only support async disposal, so the bUnit context is disposed async.
    private readonly BunitContext _ctx = new();

    public EmployeeDirectoryTests()
    {
        _ctx.JSInterop.Mode = JSRuntimeMode.Loose;
        _ctx.Services.AddMudServices();
        _ctx.Services.AddSingleton(_report);
    }

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync() => await _ctx.DisposeAsync();

    [Fact(DisplayName = "employee-directory / Select an employee")]
    public void Select_an_employee()
    {
        var cut = _ctx.Render<EmployeeDirectory>();

        cut.FindAll(".mud-list-item").Single(i => i.TextContent.Trim() == "Claire O'Donnell").Click();

        cut.WaitForAssertion(() => Assert.Contains("mud-selected-item",
            cut.FindAll(".mud-list-item").Single(i => i.TextContent.Trim() == "Claire O'Donnell").ClassName));
        Assert.Equal("57304", _report.EmployeeNumber);
        Assert.Equal("Someone@example.com", _report.Alias);
        Assert.Equal("4032", _report.CostCenter);
    }
}
