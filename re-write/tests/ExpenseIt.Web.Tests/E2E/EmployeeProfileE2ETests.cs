using ExpenseIt.Web.Tests.Harness;
using Microsoft.Playwright;
using Xunit;
using static Microsoft.Playwright.Assertions;

namespace ExpenseIt.Web.Tests.E2E;

/// <summary>employee-profile and input-validation scenarios the user sees, in a real browser.</summary>
[Collection(WebAppCollection.Name)]
[Trait("Layer", "e2e")]
public sealed class EmployeeProfileE2ETests(WebAppFixture app)
{
    [Fact(DisplayName = "employee-profile / Initial profile values")]
    public async Task Initial_profile_values()
    {
        var page = await app.OpenMainScreenAsync();

        await Expect(Email(page)).ToHaveValueAsync("Someone@example.com");
        await Expect(EmployeeNumber(page)).ToHaveValueAsync("57304");
        await Expect(page.Locator("#cost-center")).ToHaveValueAsync("Sales");

        await Evidence.ScreenshotAsync(page, "employee-profile / Initial profile values");
    }

    [Fact(DisplayName = "employee-profile / Hover over an invalid email")]
    public async Task Hover_over_an_invalid_email()
    {
        var page = await app.OpenMainScreenAsync();

        await Email(page).FillAsync("jane.doe");
        await ExpectMarkedInvalidAsync(page, Email(page));
        await Email(page).HoverAsync();

        var tooltip = page.Locator(".mud-tooltip.mud-popover-open");
        await Expect(tooltip).ToBeVisibleAsync();
        await Expect(tooltip).ToHaveTextAsync("Enter email.");
        await Expect(page.GetByText("jane.doe is not a valid email address.")).ToBeHiddenAsync();

        await Evidence.ScreenshotAsync(page, "employee-profile / Hover over an invalid email");
    }

    [Fact(DisplayName = "input-validation / Employee number uses fixed length")]
    public async Task Employee_number_uses_fixed_length()
    {
        var page = await app.OpenMainScreenAsync();

        await EmployeeNumber(page).FillAsync("999999");

        await ExpectMarkedInvalidAsync(page, EmployeeNumber(page));
        await Expect(EmployeeNumber(page)).ToHaveAccessibleDescriptionAsync("Number must be 5 digits long.");

        await Evidence.ScreenshotAsync(page, "input-validation / Employee number uses fixed length");
    }

    [Fact(DisplayName = "application-shell / Reloading the page restores the seed data")]
    public async Task Reloading_the_page_restores_the_seed_data()
    {
        var page = await app.OpenMainScreenAsync();
        await CommitEmailAsync(page, "jane@contoso.com");

        await page.ReloadAsync();
        await WebAppFixture.WaitForCircuitAsync(page);

        await Expect(Email(page)).ToHaveValueAsync("Someone@example.com");

        await Evidence.ScreenshotAsync(page, "application-shell / Reloading the page restores the seed data");
    }

    [Fact(DisplayName = "application-shell / Browser tabs have separate reports")]
    public async Task Browser_tabs_have_separate_reports()
    {
        var context = await app.NewContextAsync();
        var first = await app.OpenMainScreenAsync(context);
        await CommitEmailAsync(first, "jane@contoso.com");

        var second = await app.OpenMainScreenAsync(context);

        await Expect(Email(second)).ToHaveValueAsync("Someone@example.com");
        await Expect(Email(first)).ToHaveValueAsync("jane@contoso.com");

        await Evidence.ScreenshotAsync(second, "application-shell / Browser tabs have separate reports");
    }

    [Fact(DisplayName = "application-shell / Windows share one report")]
    public async Task Windows_share_one_report()
    {
        var page = await app.OpenMainScreenAsync();
        await CommitEmailAsync(page, "jane@contoso.com");

        await OpenCreateDialogAsync(page);

        await Expect(page.Locator("#dialog-email-alias")).ToHaveValueAsync("jane@contoso.com");

        await Evidence.ScreenshotAsync(page, "application-shell / Windows share one report");
    }

    [Fact(DisplayName = "employee-profile / Profile values carried into the dialog")]
    public async Task Profile_values_carried_into_the_dialog()
    {
        var page = await app.OpenMainScreenAsync();
        await CommitEmailAsync(page, "jane@contoso.com");
        await page.Locator("div.mud-input-control.mud-select", new() { Has = page.Locator("#cost-center") }).ClickAsync();
        await page.Locator(".mud-popover-open .mud-list-item", new() { HasText = "Marketing" }).ClickAsync();
        await Expect(page.Locator("#cost-center")).ToHaveValueAsync("Marketing");

        await OpenCreateDialogAsync(page);

        var alias = page.Locator("#dialog-email-alias");
        var costCenter = page.Locator("#dialog-cost-center");
        await Expect(alias).ToHaveValueAsync("jane@contoso.com");
        await Expect(costCenter).ToHaveValueAsync("4034");
        await Expect(alias).Not.ToBeEditableAsync();
        await Expect(page.Locator("#dialog-employee-number")).Not.ToBeEditableAsync();
        await Expect(costCenter).Not.ToBeEditableAsync();

        await Evidence.ScreenshotAsync(page, "employee-profile / Profile values carried into the dialog");
    }

    private static async Task OpenCreateDialogAsync(IPage page)
    {
        await page.GetByRole(AriaRole.Button, new() { Name = "Create Expense Report" }).ClickAsync();
        await ApplicationShellE2ETests.ExpectCreateDialogOpenAsync(page);
    }

    private static ILocator Email(IPage page) => page.Locator("#email");

    private static ILocator EmployeeNumber(IPage page) => page.Locator("#employee-number");

    /// <summary>
    ///     Types a valid email so that the server has provably run the commit: an invalid value first turns the field
    ///     red, and the valid value clears it again. Only the server sets the error state.
    /// </summary>
    private static async Task CommitEmailAsync(IPage page, string email)
    {
        await Email(page).FillAsync("not-an-email");
        await ExpectMarkedInvalidAsync(page, Email(page));
        await Email(page).FillAsync(email);
        await Expect(Email(page)).ToHaveAttributeAsync("aria-invalid", "false");
    }

    /// <summary>Invalid and outlined in red, with no message on screen (the helper line stays empty).</summary>
    private static async Task ExpectMarkedInvalidAsync(IPage page, ILocator input)
    {
        await Expect(input).ToHaveAttributeAsync("aria-invalid", "true");
        var control = page.Locator(".mud-input-control", new() { Has = input });
        await Expect(control.Locator(".mud-input.mud-input-error")).ToHaveCountAsync(1);
        await Expect(control.Locator(".mud-input-helper-text")).ToHaveTextAsync("");
    }
}
