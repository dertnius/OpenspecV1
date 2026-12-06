using ExpenseIt.Web.Validation;
using Xunit;

namespace ExpenseIt.Web.Tests.Unit;

/// <summary>input-validation rule scenarios. Named "&lt;capability&gt; / &lt;Scenario&gt;".</summary>
[Trait("Layer", "unit")]
public sealed class InputValidationTests
{
    private const string Capability = "input-validation";

    [Fact(DisplayName = Capability + " / Single valid address")]
    public void Single_valid_address() => Assert.Null(EmailRule.Validate("jane.doe@contoso.com"));

    [Fact(DisplayName = Capability + " / Address list")]
    public void Address_list() => Assert.Null(EmailRule.Validate("a@contoso.com; b@contoso.com"));

    [Fact(DisplayName = Capability + " / Surrounding text is accepted")]
    public void Surrounding_text_is_accepted() => Assert.Null(EmailRule.Validate("mail me at jane@contoso.com please"));

    [Fact(DisplayName = Capability + " / Invalid address")]
    public void Invalid_address() => Assert.Equal("jane.doe is not a valid email address.", EmailRule.Validate("jane.doe"));

    [Fact(DisplayName = Capability + " / Integer accepted")]
    public void Integer_accepted() => Assert.Null(new NumberRule().Validate("45"));

    [Fact(DisplayName = Capability + " / Negative integer accepted")]
    public void Negative_integer_accepted() => Assert.Null(new NumberRule().Validate("-10"));

    [Fact(DisplayName = Capability + " / Non-number rejected")]
    public void Non_number_rejected() => Assert.Equal("12.5 is not a number.", new NumberRule().Validate("12.5"));

    [Fact(DisplayName = Capability + " / Wrong length")]
    public void Wrong_length() => Assert.Equal("Number must be 5 digits long.", new NumberRule(5).Validate("1234"));

    [Fact(DisplayName = Capability + " / Sign counts toward the length")]
    public void Sign_counts_toward_the_length() => Assert.Null(new NumberRule(5).Validate("-1234"));

    [Fact(DisplayName = Capability + " / Correct length")]
    public void Correct_length() => Assert.Null(new NumberRule(5).Validate("57304"));
}
