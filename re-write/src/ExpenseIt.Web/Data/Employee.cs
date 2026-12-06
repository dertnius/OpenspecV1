namespace ExpenseIt.Web.Data;

/// <summary>An entry of the employee directory. <see cref="Type" /> is FTE, CSG or Vendor.</summary>
public sealed record Employee(string Name, string Type, string EmployeeNumber);
