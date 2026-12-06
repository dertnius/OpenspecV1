using ExpenseIt.Web.Tests.Harness;
using Microsoft.Playwright;
using Xunit;
using static Microsoft.Playwright.Assertions;

namespace ExpenseIt.Web.Tests.E2E;

/// <summary>application-shell scenarios in a real browser. Named "&lt;capability&gt; / &lt;Scenario&gt;".</summary>
[Collection(WebAppCollection.Name)]
[Trait("Layer", "e2e")]
public sealed class ApplicationShellE2ETests(WebAppFixture app)
{
    private const string Capability = "application-shell";

    [Fact(DisplayName = Capability + " / Open the web app")]
    public async Task Open_the_web_app()
    {
        var page = await app.OpenMainScreenAsync();

        await Expect(page).ToHaveTitleAsync("ExpenseIt Standalone");
        await Expect(page.GetByRole(AriaRole.Heading, new() { Name = "ExpenseIt Standalone", Level = 1 })).ToBeVisibleAsync();
        await Expect(FileMenu(page)).ToBeVisibleAsync();
        await Expect(HelpMenu(page)).ToBeVisibleAsync();

        await Evidence.ScreenshotAsync(page, Capability + " / Open the web app");
    }

    [Fact(DisplayName = Capability + " / Open the File menu in the web app")]
    public async Task Open_the_File_menu_in_the_web_app()
    {
        var page = await app.OpenMainScreenAsync();

        await FileMenu(page).ClickAsync();

        var items = page.GetByRole(AriaRole.Menuitem);
        await Expect(items).ToHaveCountAsync(1);
        await Expect(items.First).ToHaveTextAsync("Create Expense Report...");

        await Evidence.ScreenshotAsync(page, Capability + " / Open the File menu in the web app");
    }

    [Fact(DisplayName = Capability + " / No Exit in the web app")]
    public async Task No_Exit_in_the_web_app()
    {
        var page = await app.OpenMainScreenAsync();

        await FileMenu(page).ClickAsync();

        await Expect(page.GetByRole(AriaRole.Menuitem).First).ToBeVisibleAsync();
        await Expect(page.GetByRole(AriaRole.Menuitem, new() { Name = "Exit" })).ToHaveCountAsync(0);

        await Evidence.ScreenshotAsync(page, Capability + " / No Exit in the web app");
    }

    [Fact(DisplayName = Capability + " / Open the Help menu")]
    public async Task Open_the_Help_menu()
    {
        var page = await app.OpenMainScreenAsync();

        await HelpMenu(page).ClickAsync();

        await Expect(page.GetByRole(AriaRole.Menuitem, new() { Name = "About ExpenseIt Standalone" })).ToBeVisibleAsync();

        await Evidence.ScreenshotAsync(page, Capability + " / Open the Help menu");
    }

    [Fact(DisplayName = Capability + " / Show the About box")]
    public async Task Show_the_About_box()
    {
        var page = await app.OpenMainScreenAsync();

        await HelpMenu(page).ClickAsync();
        await page.GetByRole(AriaRole.Menuitem, new() { Name = "About ExpenseIt Standalone" }).ClickAsync();

        var dialog = page.GetByRole(AriaRole.Dialog);
        await Expect(dialog).ToBeVisibleAsync();
        await Expect(page.GetByRole(AriaRole.Menuitem)).ToHaveCountAsync(0); // the Help menu closed
        await Expect(dialog).ToContainTextAsync("ExpenseIt Standalone");
        await Expect(dialog).ToContainTextAsync("ExpenseIt Standalone Sample Application, by the WPF SDK");
        var buttons = dialog.GetByRole(AriaRole.Button);
        await Expect(buttons).ToHaveCountAsync(1);
        await Expect(buttons.First).ToHaveTextAsync("OK");

        await Evidence.ScreenshotAsync(page, Capability + " / Show the About box");

        await buttons.First.ClickAsync();
        await Expect(dialog).ToHaveCountAsync(0);
    }

    [Fact(DisplayName = Capability + " / Open the dialog from the button")]
    public async Task Open_the_dialog_from_the_button()
    {
        var page = await app.OpenMainScreenAsync();

        await page.GetByRole(AriaRole.Button, new() { Name = "Create Expense Report" }).ClickAsync();

        await ExpectCreateDialogOpenAsync(page);

        await Evidence.ScreenshotAsync(page, Capability + " / Open the dialog from the button");
    }

    [Fact(DisplayName = Capability + " / Open the command bar with Ctrl+K")]
    public async Task Open_the_command_bar_with_Ctrl_K()
    {
        var page = await app.OpenMainScreenAsync();

        await page.Keyboard.PressAsync("Control+k");

        await Expect(page.GetByRole(AriaRole.Dialog)).ToBeVisibleAsync();
        await Expect(page.Locator("#command-search")).ToBeFocusedAsync();
        await Expect(page.GetByTestId("command-list")).ToContainTextAsync("Create Expense Report");

        await Evidence.ScreenshotAsync(page, Capability + " / Open the command bar with Ctrl+K");
    }

    [Fact(DisplayName = Capability + " / Create Expense Report from the command bar")]
    public async Task Create_Expense_Report_from_the_command_bar()
    {
        var page = await app.OpenMainScreenAsync();
        await page.Keyboard.PressAsync("Control+k");
        var search = page.Locator("#command-search");
        await Expect(search).ToBeFocusedAsync();

        await search.PressSequentiallyAsync("create");
        await search.PressAsync("Enter");

        await Expect(search).ToHaveCountAsync(0);
        await ExpectCreateDialogOpenAsync(page);

        await Evidence.ScreenshotAsync(page, Capability + " / Create Expense Report from the command bar");
    }

    /// <summary>The Create Expense Report dialog is the only dialog, modal over the main screen.</summary>
    internal static async Task ExpectCreateDialogOpenAsync(IPage page)
    {
        var dialog = page.GetByRole(AriaRole.Dialog);
        await Expect(dialog).ToHaveCountAsync(1);
        await Expect(dialog).ToContainTextAsync("Create Expense Report");
        await Expect(dialog.GetByTestId("expense-grid")).ToBeVisibleAsync();
        await Expect(page.Locator(".mud-overlay")).ToBeVisibleAsync();
        await Expect(dialog).ToHaveAttributeAsync("aria-modal", "true");
    }

    private static ILocator FileMenu(IPage page) => page.GetByRole(AriaRole.Button, new() { Name = "File", Exact = true });

    private static ILocator HelpMenu(IPage page) => page.GetByRole(AriaRole.Button, new() { Name = "Help", Exact = true });
}
