using ExpenseIt.Web.Tests.Harness;
using Microsoft.Playwright;
using Xunit;
using static Microsoft.Playwright.Assertions;

namespace ExpenseIt.Web.Tests.E2E;

/// <summary>employee-directory scenarios in a real browser.</summary>
[Collection(WebAppCollection.Name)]
[Trait("Layer", "e2e")]
public sealed class EmployeeDirectoryE2ETests(WebAppFixture app)
{
    private const string Capability = "employee-directory";

    [Fact(DisplayName = Capability + " / Directory contents")]
    public async Task Directory_contents()
    {
        var page = await app.OpenMainScreenAsync();
        var seen = new List<string>();

        foreach (var (type, expected) in new[]
                 {
                     ("FTE", new[] { "Terry Adams", "Claire O'Donnell", "Palle Peterson" }),
                     ("CSG", new[] { "Amy E. Alberts" }),
                     ("Vendor", new[] { "Stefan Hesse" }),
                 })
        {
            await Radio(page, type).CheckAsync();
            await Expect(Names(page)).ToHaveTextAsync(expected);
            seen.AddRange(await Names(page).AllTextContentsAsync());
        }

        Assert.Equal(5, seen.Select(n => n.Trim()).Distinct().Count());
        await Evidence.ScreenshotAsync(page, Capability + " / Directory contents");
    }

    [Fact(DisplayName = Capability + " / Filter by CSG")]
    public async Task Filter_by_CSG()
    {
        var page = await app.OpenMainScreenAsync();

        await Radio(page, "CSG").CheckAsync();

        await Expect(Names(page)).ToHaveTextAsync(new[] { "Amy E. Alberts" });
        await Evidence.ScreenshotAsync(page, Capability + " / Filter by CSG");
    }

    [Fact(DisplayName = Capability + " / Filter by Vendor")]
    public async Task Filter_by_Vendor()
    {
        var page = await app.OpenMainScreenAsync();

        await Radio(page, "Vendor").CheckAsync();

        await Expect(Names(page)).ToHaveTextAsync(new[] { "Stefan Hesse" });
        await Evidence.ScreenshotAsync(page, Capability + " / Filter by Vendor");
    }

    [Fact(DisplayName = Capability + " / Initial filter")]
    public async Task Initial_filter()
    {
        var page = await app.OpenMainScreenAsync();

        await Expect(Radio(page, "FTE")).ToBeCheckedAsync();
        await Expect(Names(page)).ToHaveTextAsync(new[] { "Terry Adams", "Claire O'Donnell", "Palle Peterson" });
        await Evidence.ScreenshotAsync(page, Capability + " / Initial filter");
    }

    [Fact(DisplayName = Capability + " / Arrow keys change the filter")]
    public async Task Arrow_keys_change_the_filter()
    {
        var page = await app.OpenMainScreenAsync();
        await Radio(page, "FTE").FocusAsync();
        await Expect(Radio(page, "FTE")).ToBeFocusedAsync();

        await page.Keyboard.PressAsync("ArrowRight");

        await Expect(Radio(page, "CSG")).ToBeCheckedAsync();
        await Expect(Radio(page, "CSG")).ToBeFocusedAsync();
        await Expect(Names(page)).ToHaveTextAsync(new[] { "Amy E. Alberts" });
        await Evidence.ScreenshotAsync(page, Capability + " / Arrow keys change the filter");
    }

    private static ILocator Radio(IPage page, string type) => page.GetByRole(AriaRole.Radio, new() { Name = type, Exact = true });

    private static ILocator Names(IPage page) => page.GetByTestId("employee-list").Locator(".mud-list-item");
}
