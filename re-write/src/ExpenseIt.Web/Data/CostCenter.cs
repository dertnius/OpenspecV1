namespace ExpenseIt.Web.Data;

/// <summary>A cost center: the report stores <see cref="Number" />, the screen shows <see cref="Name" />.</summary>
public sealed record CostCenter(string Number, string Name);
