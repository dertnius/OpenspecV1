using ExpenseIt.Web.Tests.Harness;
using Microsoft.Playwright;
using Xunit;
using static Microsoft.Playwright.Assertions;

namespace ExpenseIt.Web.Tests.E2E;

/// <summary>expense-line-items scenarios the user sees in the Create Expense Report dialog, in a real browser.</summary>
[Collection(WebAppCollection.Name)]
[Trait("Layer", "e2e")]
public sealed class ExpenseLineItemsE2ETests(WebAppFixture app)
{
    private const string Capability = "expense-line-items";

    private static readonly string[][] Seed =
    [
        ["Meal", "Mexican Lunch", "12"],
        ["Meal", "Italian Dinner", "45"],
        ["Education", "Developer Conference", "90"],
        ["Travel", "Taxi", "70"],
        ["Travel", "Hotel", "60"],
    ];

    [Fact(DisplayName = Capability + " / Initial grid contents")]
    public async Task Initial_grid_contents()
    {
        var page = await OpenDialogAsync();

        var rows = Rows(page);
        await Expect(rows).ToHaveCountAsync(Seed.Length);
        for (var i = 0; i < Seed.Length; i++)
        {
            await Expect(rows.Nth(i).Locator("td")).ToHaveTextAsync(Seed[i]);
        }

        await Evidence.ScreenshotAsync(page, Capability + " / Initial grid contents");
    }

    [Fact(DisplayName = Capability + " / Grid columns")]
    public async Task Grid_columns()
    {
        var page = await OpenDialogAsync();

        var headers = page.GetByTestId("expense-grid").Locator("thead th");
        await Expect(headers).ToHaveTextAsync(["Expense type", "Description", "Cost"]);
        await Expect(Rows(page)).ToHaveCountAsync(Seed.Length); // no blank placeholder row
        await Expect(page.Locator("[data-cell='cost-0']")).ToHaveCSSAsync("text-align", "right");
        await Expect(headers.Nth(2).Locator(".sortable-column-header")).ToHaveCSSAsync("text-align", "right");

        await Evidence.ScreenshotAsync(page, Capability + " / Grid columns");
    }

    [Fact(DisplayName = Capability + " / Add a new expense row")]
    public async Task Add_a_new_expense_row()
    {
        var page = await OpenDialogAsync();
        await Expect(Rows(page)).ToHaveCountAsync(5);

        await page.GetByRole(AriaRole.Button, new() { Name = "Add Expense" }).ClickAsync();

        var rows = Rows(page);
        await Expect(rows).ToHaveCountAsync(6);
        var last = rows.Nth(5);
        await Expect(last.Locator("td")).ToHaveTextAsync(["(Expense type)", "(Description)", "0"]);
        await Expect(last).ToHaveClassAsync(new System.Text.RegularExpressions.Regex("expense-grid-selected"));
        await Expect(page.Locator("[data-cell='type-5']")).ToBeFocusedAsync();

        await Evidence.ScreenshotAsync(page, Capability + " / Add a new expense row");
    }

    private async Task<IPage> OpenDialogAsync()
    {
        var page = await app.OpenMainScreenAsync();
        await page.GetByRole(AriaRole.Button, new() { Name = "Create Expense Report" }).ClickAsync();
        await ApplicationShellE2ETests.ExpectCreateDialogOpenAsync(page);
        return page;
    }

    private static ILocator Rows(IPage page) => page.GetByTestId("expense-grid").Locator("tbody tr");
}
