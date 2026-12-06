using System.Diagnostics;
using System.Net;
using System.Net.Sockets;
using Microsoft.Playwright;
using Xunit;

namespace ExpenseIt.Web.Tests.Harness;

/// <summary>
///     Starts the built web app as a child process on a free local port, and one headless Chromium for all e2e
///     tests. Each test opens its own browser context, so each test gets its own circuit and its own report.
/// </summary>
public sealed class WebAppFixture : IAsyncLifetime
{
#if DEBUG
    private const string Configuration = "Debug";
#else
    private const string Configuration = "Release";
#endif

    private Process? _app;
    private IPlaywright? _playwright;
    private readonly List<string> _appOutput = new();

    public string BaseUrl { get; private set; } = "";

    public IBrowser Browser { get; private set; } = null!;

    public async Task InitializeAsync()
    {
        var port = FreePort();
        BaseUrl = $"http://127.0.0.1:{port}";
        var appDir = Path.Combine(RepoPaths.ReWrite, "src", "ExpenseIt.Web", "bin", Configuration, "net10.0");
        var appDll = Path.Combine(appDir, "ExpenseIt.Web.dll");
        if (!File.Exists(appDll))
        {
            throw new FileNotFoundException("Build the web app first (dotnet build re-write/ExpenseIt.Web.slnx).", appDll);
        }

        // DOTNET_HOST_PATH is set by "dotnet test"; fall back to dotnet on the PATH.
        var dotnet = Environment.GetEnvironmentVariable("DOTNET_HOST_PATH") ?? "dotnet";
        var start = new ProcessStartInfo(dotnet, $"\"{appDll}\" --urls {BaseUrl}")
        {
            WorkingDirectory = appDir,
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
        };
        // Development loads the static web assets manifest, so MudBlazor's CSS and JS are served from the build output.
        start.Environment["ASPNETCORE_ENVIRONMENT"] = "Development";
        _app = Process.Start(start) ?? throw new InvalidOperationException("Could not start the web app.");
        _app.OutputDataReceived += (_, e) => { lock (_appOutput) { if (e.Data != null) _appOutput.Add(e.Data); } };
        _app.ErrorDataReceived += (_, e) => { lock (_appOutput) { if (e.Data != null) _appOutput.Add(e.Data); } };
        _app.BeginOutputReadLine();
        _app.BeginErrorReadLine();

        await WaitForAppAsync();

        _playwright = await Playwright.CreateAsync();
        Browser = await _playwright.Chromium.LaunchAsync(new BrowserTypeLaunchOptions { Headless = true });
    }

    /// <summary>A new page in a new browser context, already on the main screen with the circuit connected.</summary>
    public async Task<IPage> OpenMainScreenAsync(IBrowserContext? context = null)
    {
        context ??= await NewContextAsync();
        var page = await context.NewPageAsync();
        await GotoMainScreenAsync(page);
        return page;
    }

    public Task<IBrowserContext> NewContextAsync() =>
        Browser.NewContextAsync(new BrowserNewContextOptions { ViewportSize = new ViewportSize { Width = 1024, Height = 640 } });

    /// <summary>Loads the site root and waits until the interactive circuit is up.</summary>
    public async Task GotoMainScreenAsync(IPage page)
    {
        await page.GotoAsync(BaseUrl + "/");
        await WaitForCircuitAsync(page);
    }

    /// <summary>Blazor Server prerenders first; wait until the circuit is connected before interacting.</summary>
    public static async Task WaitForCircuitAsync(IPage page)
    {
        await page.WaitForFunctionAsync(
            "() => window.Blazor !== undefined && document.querySelector('.mud-popover-provider') !== null");
        // The popover provider only renders interactively; give the circuit a moment to attach event handlers.
        await page.WaitForLoadStateAsync(LoadState.NetworkIdle);
    }

    public async Task DisposeAsync()
    {
        if (Browser != null)
        {
            await Browser.CloseAsync();
        }

        _playwright?.Dispose();
        if (_app is { HasExited: false })
        {
            _app.Kill(entireProcessTree: true);
            await _app.WaitForExitAsync();
        }

        _app?.Dispose();
    }

    private async Task WaitForAppAsync()
    {
        using var http = new HttpClient();
        var deadline = DateTime.UtcNow.AddSeconds(30);
        while (DateTime.UtcNow < deadline)
        {
            if (_app!.HasExited)
            {
                break;
            }

            try
            {
                var response = await http.GetAsync(BaseUrl + "/");
                if (response.StatusCode == HttpStatusCode.OK)
                {
                    return;
                }
            }
            catch (HttpRequestException)
            {
                // Not listening yet.
            }

            await Task.Delay(250);
        }

        string output;
        lock (_appOutput) { output = string.Join(Environment.NewLine, _appOutput); }
        throw new TimeoutException($"The web app did not answer on {BaseUrl} within 30 seconds. Output:{Environment.NewLine}{output}");
    }

    private static int FreePort()
    {
        var listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        var port = ((IPEndPoint)listener.LocalEndpoint).Port;
        listener.Stop();
        return port;
    }
}

[CollectionDefinition(Name)]
public sealed class WebAppCollection : ICollectionFixture<WebAppFixture>
{
    public const string Name = "Web app";
}
