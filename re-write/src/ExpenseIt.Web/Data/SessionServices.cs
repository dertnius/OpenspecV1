using ExpenseIt.Web.Model;

namespace ExpenseIt.Web.Data;

public static class SessionServices
{
    /// <summary>
    ///     Registers one <see cref="ExpenseReport" /> per circuit (one loaded page in one browser tab), created from
    ///     the seed data. A reload starts a new circuit and with it a fresh report. See the application-shell spec,
    ///     "Shared in-memory expense data".
    /// </summary>
    public static IServiceCollection AddExpenseItSession(this IServiceCollection services) =>
        services.AddScoped(_ => SeedData.CreateReport());
}
