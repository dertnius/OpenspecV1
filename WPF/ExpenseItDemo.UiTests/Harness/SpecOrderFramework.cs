using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using Xunit.Abstractions;
using Xunit.Sdk;

[assembly: Xunit.TestFramework("ExpenseItDemo.UiTests.Harness.SpecOrderFramework", "ExpenseItDemo.UiTests")]

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     xUnit's default framework, except that the run's test cases are sorted into spec order (see
    ///     <see cref="ScenarioOrderer" />) before xUnit groups them by class. xUnit 2 runs classes in the order they
    ///     first appear, so the capabilities, not just the tests inside each class, follow the matrix.
    /// </summary>
    public class SpecOrderFramework : XunitTestFramework
    {
        public SpecOrderFramework(IMessageSink messageSink) : base(messageSink)
        {
        }

        protected override ITestFrameworkExecutor CreateExecutor(AssemblyName assemblyName)
        {
            return new Executor(assemblyName, SourceInformationProvider, DiagnosticMessageSink);
        }

        private sealed class Executor : XunitTestFrameworkExecutor
        {
            public Executor(AssemblyName assemblyName, ISourceInformationProvider sourceInformationProvider, IMessageSink diagnosticMessageSink)
                : base(assemblyName, sourceInformationProvider, diagnosticMessageSink)
            {
            }

            protected override async void RunTestCases(IEnumerable<IXunitTestCase> testCases, IMessageSink executionMessageSink,
                ITestFrameworkExecutionOptions executionOptions)
            {
                using var runner = new XunitTestAssemblyRunner(TestAssembly, ScenarioOrderer.Sort(testCases).ToList(),
                    DiagnosticMessageSink, executionMessageSink, executionOptions);
                await runner.RunAsync();
            }
        }
    }
}
