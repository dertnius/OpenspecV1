using MudBlazor;

namespace ExpenseIt.Web.Components.CreateReport;

/// <summary>
///     The Create Expense Report command (application-shell, "Open the Create Expense Report dialog"). The button, the
///     File menu item and the command bar all run it, so the three entry points open the same dialog the same way.
///     Scoped, like the <see cref="IDialogService" /> it uses.
/// </summary>
public sealed class CreateExpenseReportCommand(IDialogService dialogs)
{
    public const string Name = "Create Expense Report";

    // Modal overlay that Esc and the close button close (decision D1). A click on the backdrop doesn't close it,
    // like the desktop dialog, which ignores clicks on its owner.
    private static readonly DialogOptions Options = new()
    {
        CloseButton = true,
        CloseOnEscapeKey = true,
        BackdropClick = false,
        MaxWidth = MaxWidth.Medium,
        FullWidth = true,
    };

    /// <summary>Opens the dialog. The task completes once it is shown, not when it closes.</summary>
    public Task ExecuteAsync() => dialogs.ShowAsync<CreateExpenseReportDialog>(Name, Options);
}
