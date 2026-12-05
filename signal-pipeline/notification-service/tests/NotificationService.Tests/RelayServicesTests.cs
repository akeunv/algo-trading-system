using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Testing;
using Microsoft.Extensions.Options;
using Microsoft.Extensions.Time.Testing;

namespace NotificationService.Tests;

public class RelayServicesTests
{
    private const string Source = "Example.SignalApp_0000000000000";

    private readonly FakeTimeProvider clock = new(new DateTimeOffset(2026, 1, 5, 9, 30, 0, TimeSpan.Zero));

    private readonly FakeToastSource source = new();

    private readonly FakeDesk desk = new();

    /// <summary>The services as the program registers them, with the fakes in place of Windows,
    /// the desk and the clock.</summary>
    private ServiceProvider Services(Dictionary<string, string?> settings)
    {
        IConfiguration configuration = new ConfigurationBuilder().AddInMemoryCollection(settings).Build();
        IServiceCollection services = new ServiceCollection().AddFakeLogging().AddSignalRelay(configuration);

        services.AddSingleton<IToastSource>(source);
        services.AddSingleton<TimeProvider>(clock);
        services.AddHttpClient<OrderClient>().ConfigurePrimaryHttpMessageHandler(() => desk);

        return services.BuildServiceProvider();
    }

    [Fact]
    public void AsksForTheSourceAppWhenItIsNotSet()
    {
        using ServiceProvider services = Services([]);

        var error = Assert.Throws<OptionsValidationException>(() => services.GetRequiredService<IOptions<RelayOptions>>().Value);

        Assert.Equal(
            ["Relay:SourcePackage is not set; set it to the package family name of the app whose notifications carry the signals"],
            error.Failures);
    }

    [Theory]
    [InlineData("PollInterval")]
    [InlineData("FreshnessWindow")]
    [InlineData("Timeout")]
    public void NamesTheSettingThatIsOutOfRange(string setting)
    {
        using ServiceProvider services = Services(new() { ["Relay:SourcePackage"] = Source, [$"Relay:{setting}"] = "00:00:00" });

        var error = Assert.Throws<OptionsValidationException>(() => services.GetRequiredService<IOptions<RelayOptions>>().Value);

        Assert.Equal([$"Relay:{setting} must be above zero, such as 00:00:05 for five seconds"], error.Failures);
    }

    [Fact]
    public void NamesABackendUrlThatIsNotAbsolute()
    {
        using ServiceProvider services = Services(new() { ["Relay:SourcePackage"] = Source, ["Relay:BackendUrl"] = "desk/order" });

        var error = Assert.Throws<OptionsValidationException>(() => services.GetRequiredService<IOptions<RelayOptions>>().Value);

        Assert.Equal(["Relay:BackendUrl must be an absolute address, such as http://127.0.0.1:5000"], error.Failures);
    }

    [Fact]
    public void ReportsEverySettingThatIsWrongAtOnce()
    {
        using ServiceProvider services = Services(new() { ["Relay:PollInterval"] = "00:00:00", ["Relay:Timeout"] = "-00:00:01" });

        var error = Assert.Throws<OptionsValidationException>(() => services.GetRequiredService<IOptions<RelayOptions>>().Value);

        Assert.Equal(3, error.Failures.Count());
        Assert.StartsWith("Relay:SourcePackage is not set", error.Failures.First());
    }

    [Fact]
    public async Task GivesUpOnADeskThatTakesLongerThanTheTimeout()
    {
        using ServiceProvider services = Services(new() { ["Relay:SourcePackage"] = Source, ["Relay:Timeout"] = "00:00:00.100" });
        IHostedService worker = Assert.Single(services.GetServices<IHostedService>());
        FakeLogCollector log = services.GetFakeLogCollector();

        desk.Delay = TimeSpan.FromSeconds(10);
        source.Returns(() => new Toast(1, Source, clock.GetUtcNow(), ["MALC", """{"Strategy":"MALC","Direction":"SELL"}"""]));

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(
            () => log.GetSnapshot().Any(record => record.Level == LogLevel.Warning),
            () => clock.Advance(TimeSpan.FromMilliseconds(100)));
        await worker.StopAsync(CancellationToken.None);

        Assert.Equal("Could not send MALC SELL to the desk: no response within 0.1 s", log.LatestRecord.Message);
        Assert.Empty(desk.Orders);
    }

    [Fact]
    public async Task RelaysASignalToTheDeskAtTheConfiguredAddress()
    {
        using ServiceProvider services = Services(new() { ["Relay:SourcePackage"] = Source, ["Relay:BackendUrl"] = "http://127.0.0.1:5005" });
        IHostedService worker = Assert.Single(services.GetServices<IHostedService>());

        source.Returns(() => new Toast(1, Source, clock.GetUtcNow(), ["MALC", """{"Strategy":"MALC","Direction":"SELL"}"""]));

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(() => desk.Orders.Count > 0, () => clock.Advance(TimeSpan.FromMilliseconds(100)));
        await worker.StopAsync(CancellationToken.None);

        (Uri? url, string body) = Assert.Single(desk.Orders);

        Assert.Equal("http://127.0.0.1:5005/order", url?.ToString());
        Assert.Equal("""{"Strategy":"MALC","Direction":"SELL"}""", body);
    }
}
