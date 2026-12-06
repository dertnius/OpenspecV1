namespace ExpenseIt.Web.Validation;

/// <summary>
///     The number rule of the input-validation spec, ported from the WPF <c>NumberValidationRule</c> unchanged:
///     any value <see cref="int.TryParse(string?, out int)" /> accepts (sign and whitespace included), optionally with
///     a fixed raw length.
/// </summary>
public sealed class NumberRule(int? fixedLength = null)
{
    /// <summary>The Employee Number field's rule: fixed length 5.</summary>
    public static NumberRule EmployeeNumber { get; } = new(5);

    /// <summary>Null when <paramref name="value" /> is valid, otherwise the validation message.</summary>
    public string? Validate(string? value)
    {
        if (!int.TryParse(value, out _))
        {
            return $"{value} is not a number.";
        }

        return fixedLength is { } length && value!.Length != length ? $"Number must be {length} digits long." : null;
    }
}
