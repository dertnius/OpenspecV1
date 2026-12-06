using Bunit;
using ExpenseIt.Web.Components.LineItems;
using ExpenseIt.Web.Data;
using ExpenseIt.Web.Model;
using Microsoft.Extensions.DependencyInjection;
using MudBlazor.Services;
using Xunit;

namespace ExpenseIt.Web.Tests.Unit;

/// <summary>
///     expense-line-items scenarios whose outcome is the report's line items. bUnit renders the grid against a seeded
///     report the test holds. Cells carry <c>data-cell="&lt;column&gt;-&lt;index in the report&gt;"</c>.
/// </summary>
[Trait("Layer", "unit")]
public sealed class ExpenseLineItemsTests : IAsyncLifetime
{
    private const string Capability = "expense-line-items";
    private const int Taxi = 3;
    private readonly ExpenseReport _report = SeedData.CreateReport();

    // MudBlazor registers services that only support async disposal, so the bUnit context is disposed async.
    private readonly BunitContext _ctx = new();

    public ExpenseLineItemsTests()
    {
        _ctx.JSInterop.Mode = JSRuntimeMode.Loose;
        _ctx.Services.AddMudServices();
        _ctx.Services.AddSingleton(_report);
    }

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync() => await _ctx.DisposeAsync();

    [Fact(DisplayName = Capability + " / Line item holds three fields")]
    public void Line_item_holds_three_fields()
    {
        _report.LineItems.Clear();
        _report.LineItems.Add(new LineItem { Type = "Meal", Description = "Mexican Lunch", Cost = 12 });

        var cut = _ctx.Render<ExpenseGrid>();

        var cells = cut.Find("tbody tr").QuerySelectorAll("td").Select(td => td.TextContent.Trim()).ToList();
        Assert.Equal(new[] { "Meal", "Mexican Lunch", "12" }, cells);
    }

    [Fact(DisplayName = Capability + " / Edit a description")]
    public void Edit_a_description()
    {
        var cut = _ctx.Render<ExpenseGrid>();

        cut.Find($"[data-cell='description-{Taxi}']").DoubleClick();
        var editor = cut.Find($"#description-{Taxi}-editor");
        editor.Input("Airport taxi");
        editor.KeyDown("Enter");

        Assert.Equal("Airport taxi", _report.LineItems[Taxi].Description);
        cut.WaitForAssertion(() => Assert.Equal("Airport taxi", cut.Find($"[data-cell='description-{Taxi}']").TextContent.Trim()));
    }

    [Fact(DisplayName = Capability + " / Non-numeric cost is rejected")]
    public void Non_numeric_cost_is_rejected()
    {
        var cut = _ctx.Render<ExpenseGrid>();

        cut.Find($"[data-cell='cost-{Taxi}']").DoubleClick();
        cut.Find($"#cost-{Taxi}-editor").Input("abc");

        var editor = cut.Find($"#cost-{Taxi}-editor");
        Assert.Equal("true", editor.GetAttribute("aria-invalid"));
        Assert.NotNull(editor.Closest(".mud-input-control")!.QuerySelector(".mud-input.mud-input-error"));
        Assert.Equal("abc is not a number.", cut.Find($"#cost-{Taxi}-error").TextContent);
        Assert.Equal(70, _report.LineItems[Taxi].Cost);

        // Enter doesn't end the edit while the cost is invalid, like the desktop grid.
        editor.KeyDown("Enter");
        Assert.NotNull(cut.Find($"#cost-{Taxi}-editor"));
        Assert.Equal(70, _report.LineItems[Taxi].Cost);
    }

    [Fact(DisplayName = Capability + " / Delete a row")]
    public void Delete_a_row()
    {
        var cut = _ctx.Render<ExpenseGrid>();

        cut.FindAll("tbody tr").Single(tr => tr.TextContent.Contains("Taxi")).Click();
        cut.WaitForAssertion(() => Assert.Contains("expense-grid-selected", cut.FindAll("tbody tr")[Taxi].ClassName));
        Assert.Empty(cut.FindAll("input")); // not in edit mode
        cut.Find($"[data-cell='type-{Taxi}']").KeyDown("Delete");

        Assert.Equal(4, _report.LineItems.Count);
        Assert.DoesNotContain(_report.LineItems, i => i.Description == "Taxi");
        cut.WaitForAssertion(() => Assert.DoesNotContain("Taxi", cut.Find("tbody").TextContent));
    }
}
