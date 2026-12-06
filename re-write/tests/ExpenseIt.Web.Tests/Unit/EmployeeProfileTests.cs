using Bunit;
using ExpenseIt.Web.Components.Profile;
using ExpenseIt.Web.Data;
using ExpenseIt.Web.Model;
using Microsoft.Extensions.DependencyInjection;
using MudBlazor;
using MudBlazor.Services;
using Xunit;

namespace ExpenseIt.Web.Tests.Unit;

/// <summary>
///     employee-profile scenarios whose outcome is the report's value, which no screen shows. bUnit renders the
///     profile against a report the test holds.
/// </summary>
[Trait("Layer", "unit")]
public sealed class EmployeeProfileTests : IAsyncLifetime
{
    private const string Capability = "employee-profile";
    private readonly ExpenseReport _report = SeedData.CreateReport();

    // MudBlazor registers services that only support async disposal, so the bUnit context is disposed async.
    private readonly BunitContext _ctx = new();

    public EmployeeProfileTests()
    {
        _ctx.JSInterop.Mode = JSRuntimeMode.Loose;
        _ctx.Services.AddMudServices();
        _ctx.Services.AddSingleton(_report);
    }

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync() => await _ctx.DisposeAsync();

    private IRenderedComponent<T> Render<T>() where T : Microsoft.AspNetCore.Components.IComponent => _ctx.Render<T>();

    [Fact(DisplayName = Capability + " / Valid email updates the report")]
    public void Valid_email_updates_the_report()
    {
        var cut = Render<EmployeeProfile>();

        cut.Find("#email").Input("jane@contoso.com");

        Assert.Equal("jane@contoso.com", _report.Alias);
    }

    [Fact(DisplayName = Capability + " / Invalid email is not committed")]
    public void Invalid_email_is_not_committed()
    {
        var cut = Render<EmployeeProfile>();

        cut.Find("#email").Input("not-an-email");

        Assert.Equal("Someone@example.com", _report.Alias);
        AssertMarkedInvalid(cut, "email");
    }

    [Fact(DisplayName = Capability + " / Five-digit number accepted")]
    public void Five_digit_number_accepted()
    {
        var cut = Render<EmployeeProfile>();

        cut.Find("#employee-number").Input("12345");

        Assert.Equal("12345", _report.EmployeeNumber);
    }

    [Fact(DisplayName = Capability + " / Wrong length rejected")]
    public void Wrong_length_rejected()
    {
        var cut = Render<EmployeeProfile>();

        cut.Find("#employee-number").Input("123");

        AssertMarkedInvalid(cut, "employee-number");
        var input = cut.Find("#employee-number");
        Assert.Equal("employee-number-error", input.GetAttribute("aria-describedby"));
        Assert.Equal("Number must be 5 digits long.", cut.Find("#employee-number-error").TextContent);
        Assert.Equal("57304", _report.EmployeeNumber);
    }

    [Fact(DisplayName = Capability + " / Choose a cost center")]
    public void Choose_a_cost_center()
    {
        var popovers = Render<MudPopoverProvider>();
        var cut = Render<EmployeeProfile>();

        cut.FindComponent<MudSelect<string>>().Find("div.mud-input-control").MouseDown();
        popovers.WaitForAssertion(() => Assert.NotEmpty(popovers.FindAll(".mud-list-item")));
        popovers.FindAll(".mud-list-item").Single(i => i.TextContent.Trim() == "Marketing").Click();

        Assert.Equal("4034", _report.CostCenter);
    }

    /// <summary>Invalid and outlined in red (the input's error class), with no message on screen (empty helper text).</summary>
    private static void AssertMarkedInvalid(IRenderedComponent<EmployeeProfile> cut, string inputId)
    {
        var input = cut.Find($"#{inputId}");
        Assert.Equal("true", input.GetAttribute("aria-invalid"));
        var control = input.Closest(".mud-input-control")!;
        Assert.NotNull(control.QuerySelector(".mud-input.mud-input-error"));
        Assert.All(control.QuerySelectorAll(".mud-input-helper-text"), h => Assert.Equal("", h.TextContent.Trim()));
    }
}
