using System.Text.RegularExpressions;

namespace ExpenseIt.Web.Validation;

/// <summary>
///     The email rule of the input-validation spec, ported from the WPF <c>EmailValidationRule</c> unchanged: the
///     pattern is not anchored, so surrounding text and lists separated by "," or ";" pass.
/// </summary>
public static partial class EmailRule
{
    /// <summary>Null when <paramref name="value" /> is valid, otherwise the validation message.</summary>
    public static string? Validate(string? value) =>
        value != null && Pattern().IsMatch(value) ? null : $"{value} is not a valid email address.";

    [GeneratedRegex(@"\w+([-+.]\w+)*@\w+([-.]\w+)*\.\w+([-.]\w+)*([,;]\s*\w+([-+.]\w+)*@\w+([-.]\w+)*\.\w+([-.]\w+)*)*")]
    private static partial Regex Pattern();
}
