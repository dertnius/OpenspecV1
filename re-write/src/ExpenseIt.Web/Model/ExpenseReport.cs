using System.ComponentModel;

namespace ExpenseIt.Web.Model;

/// <summary>
///     The expense report of one session. Ported from the WPF <c>ExpenseReport</c>. Registered as a scoped service,
///     so each circuit (one loaded page in one browser tab) gets its own instance.
/// </summary>
public sealed class ExpenseReport : INotifyPropertyChanged
{
    private string _alias = "";
    private string _costCenter = "";
    private string _employeeNumber = "";

    public ExpenseReport()
    {
        LineItems.LineItemCostChanged += (_, _) => OnPropertyChanged(nameof(TotalExpenses));
    }

    public string Alias
    {
        get => _alias;
        set
        {
            _alias = value;
            OnPropertyChanged(nameof(Alias));
        }
    }

    public string CostCenter
    {
        get => _costCenter;
        set
        {
            _costCenter = value;
            OnPropertyChanged(nameof(CostCenter));
        }
    }

    public string EmployeeNumber
    {
        get => _employeeNumber;
        set
        {
            _employeeNumber = value;
            OnPropertyChanged(nameof(EmployeeNumber));
        }
    }

    /// <summary>The sum of all costs, recalculated on every read.</summary>
    public int TotalExpenses => LineItems.Sum(item => item.Cost);

    public LineItemCollection LineItems { get; } = new();

    public event PropertyChangedEventHandler? PropertyChanged;

    private void OnPropertyChanged(string name)
    {
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
    }
}
