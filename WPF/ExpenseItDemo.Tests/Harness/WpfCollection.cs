using Xunit;

namespace ExpenseItDemo.Tests.Harness
{
    /// <summary>
    ///     Every test that touches the shared WPF application or its resources joins this collection,
    ///     so these tests never run in parallel with each other.
    ///     Usage: put <c>[Collection(WpfCollection.Name)]</c> on the test class.
    /// </summary>
    [CollectionDefinition(Name, DisableParallelization = true)]
    public sealed class WpfCollection
    {
        public const string Name = "WPF";
    }
}
