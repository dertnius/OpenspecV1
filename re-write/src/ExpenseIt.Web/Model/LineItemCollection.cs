using System.Collections.ObjectModel;
using System.Collections.Specialized;
using System.ComponentModel;

namespace ExpenseIt.Web.Model;

/// <summary>
///     The report's line items. Ported from the WPF <c>LineItemCollection</c>: it raises
///     <see cref="LineItemCostChanged" /> when an item's cost changes, and not when an item is added or removed
///     (the known gap in the expense-totals spec).
/// </summary>
public sealed class LineItemCollection : ObservableCollection<LineItem>
{
    public LineItemCollection()
    {
        CollectionChanged += OnItemsChanged;
    }

    public event EventHandler? LineItemCostChanged;

    private void OnItemsChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        if (e.Action == NotifyCollectionChangedAction.Add && e.NewItems != null)
        {
            foreach (LineItem item in e.NewItems)
            {
                item.PropertyChanged += OnItemPropertyChanged;
            }
        }
    }

    private void OnItemPropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(LineItem.Cost))
        {
            LineItemCostChanged?.Invoke(this, EventArgs.Empty);
        }
    }
}
