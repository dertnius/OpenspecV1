using System.ComponentModel;

namespace ExpenseIt.Web.Model;

/// <summary>One expense row. Ported from the WPF <c>LineItem</c>; same defaults.</summary>
public sealed class LineItem : INotifyPropertyChanged
{
    private int _cost;
    private string _description = "(Description)";
    private string _type = "(Expense type)";

    public string Type
    {
        get => _type;
        set => Set(ref _type, value, nameof(Type));
    }

    public string Description
    {
        get => _description;
        set => Set(ref _description, value, nameof(Description));
    }

    public int Cost
    {
        get => _cost;
        set => Set(ref _cost, value, nameof(Cost));
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private void Set<T>(ref T field, T value, string name)
    {
        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
    }
}
