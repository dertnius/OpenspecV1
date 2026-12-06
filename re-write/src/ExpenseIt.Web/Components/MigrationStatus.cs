namespace ExpenseIt.Web.Components;

/// <summary>
///     Which WPF screens are already migrated. Commands that open a screen that isn't migrated yet are shown
///     disabled with <see cref="NotMigratedTooltip" />. The change that migrates the screen sets its flag to true.
/// </summary>
public static class MigrationStatus
{
    public const string NotMigratedTooltip = "Not migrated yet";

    /// <summary>The Create Expense Report dialog (expense-line-items and related capabilities).</summary>
    public static bool CreateExpenseReportDialog => false;
}
