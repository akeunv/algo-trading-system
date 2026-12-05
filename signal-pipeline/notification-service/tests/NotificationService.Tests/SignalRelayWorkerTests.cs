using System.Net;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Testing;
using Microsoft.Extensions.Options;
using Microsoft.Extensions.Time.Testing;
using Windows.UI.Notifications.Management;

namespace NotificationService.Tests;

public sealed class SignalRelayWorkerTests : IDisposable
{
    private const string Source = "Example.SignalApp_0000000000000";

    private const string Buy = """{"Strategy":"MALC","Direction":"BUY","Price":2345.67}""";

    private static readonly DateTimeOffset Now = new(2026, 1, 5, 9, 30, 0, TimeSpan.Zero);

    private readonly FakeTimeProvider clock = new(Now);

    private readonly FakeToastSource source = new();

    private readonly FakeDesk desk = new();

    private readonly FakeLogger<SignalRelayWorker> logger = new();

    private readonly RelayOptions options = new() { SourcePackage = Source };

    private readonly string folder = Directory.CreateTempSubdirectory("relay-tests-").FullName;

    private string HeartbeatPath => Path.Combine(folder, "notification-service.heartbeat");

    public void Dispose() => Directory.Delete(folder, recursive: true);

    private SignalRelayWorker Worker(string? heartbeatPath = null) => new(
        source,
        new ToastFilter(Source, options.FreshnessWindow, clock),
        new OrderClient(new HttpClient(desk) { BaseAddress = options.BackendUrl }),
        clock,
        Options.Create(new RelayOptions { SourcePackage = Source, HeartbeatPath = heartbeatPath }),
        logger);

    private Toast ToastOf(string body, string package = Source)
        => new(1, package, clock.GetUtcNow(), ["MALC", body]);

    [Fact]
    public async Task SendsTheSignalOfAFreshToast()
    {
        Toast toast = ToastOf(Buy);
        source.Returns(() => toast);
        clock.Advance(TimeSpan.FromMilliseconds(250));

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Equal(Buy, Assert.Single(desk.Orders).Body);
        Assert.Equal("Sent MALC BUY at 2345.67, 0.25 s after the alert", logger.LatestRecord.Message);
    }

    [Fact]
    public async Task LeavesThePriceOutOfTheLogWhenTheSignalHasNone()
    {
        source.Returns(() => ToastOf("""{"Strategy":"MALC","Direction":"CLOSE_BUY"}"""));

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Equal("""{"Strategy":"MALC","Direction":"CLOSE_BUY"}""", Assert.Single(desk.Orders).Body);
        Assert.Equal("Sent MALC CLOSE_BUY, 0.00 s after the alert", logger.LatestRecord.Message);
    }

    [Fact]
    public async Task DoesNothingWhenThereIsNoToast()
    {
        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Empty(desk.Orders);
        Assert.Equal(0, logger.Collector.Count);
    }

    [Fact]
    public async Task LeavesAToastFromAnotherAppAlone()
    {
        source.Returns(() => ToastOf(Buy, package: "Contoso.Mail_8wekyb3d8bbwe"));

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Empty(desk.Orders);
        Assert.Equal(0, logger.Collector.Count);
    }

    [Fact]
    public async Task LogsAnAlertThatIsNotASignalOnOneLine()
    {
        source.Returns(() => ToastOf("Price crossed\n2345"));

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Empty(desk.Orders);
        Assert.Equal("Ignored a non-signal alert: \"Price crossed 2345\"", logger.LatestRecord.Message);
    }

    [Fact]
    public async Task WarnsWhenTheDeskCannotBeReached()
    {
        source.Returns(() => ToastOf(Buy));
        desk.Failure = new HttpRequestException("No connection could be made");

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Equal(LogLevel.Warning, logger.LatestRecord.Level);
        Assert.Equal("Could not send MALC BUY to the desk: No connection could be made", logger.LatestRecord.Message);
    }

    [Fact]
    public async Task WarnsWhenTheDeskAnswersWithAnError()
    {
        source.Returns(() => ToastOf(Buy));
        desk.Status = HttpStatusCode.InternalServerError;

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Equal(LogLevel.Warning, logger.LatestRecord.Level);
        Assert.StartsWith("Could not send MALC BUY to the desk: ", logger.LatestRecord.Message);
    }

    [Fact]
    public async Task WarnsWhenTheDeskTakesTooLong()
    {
        source.Returns(() => ToastOf(Buy));
        desk.Failure = new TaskCanceledException("The request was canceled due to the timeout");

        await Worker().RelayLatestAsync(CancellationToken.None);

        Assert.Equal(LogLevel.Warning, logger.LatestRecord.Level);
        Assert.Equal("Could not send MALC BUY to the desk: no response within 5 s", logger.LatestRecord.Message);
    }

    [Fact]
    public async Task LetsTheCancellationThroughWhenStopping()
    {
        source.Returns(() => ToastOf(Buy));

        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => Worker().RelayLatestAsync(new CancellationToken(canceled: true)));
        Assert.DoesNotContain(logger.Collector.GetSnapshot(), record => record.Level == LogLevel.Warning);
    }

    [Fact]
    public async Task NamesTheSourceAndTheDeskWhenItStarts()
    {
        using SignalRelayWorker worker = Worker();

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(() => logger.Collector.Count > 0, () => { });
        await worker.StopAsync(CancellationToken.None);

        Assert.Equal($"Relaying {Source} signals to 127.0.0.1:5000", logger.Collector.GetSnapshot()[0].Message);
    }

    [Fact]
    public async Task WarnsWhenNotificationAccessIsNotAllowed()
    {
        source.AccessStatus = UserNotificationListenerAccessStatus.Denied;
        using SignalRelayWorker worker = Worker();

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(() => logger.Collector.Count > 1, () => { });
        await worker.StopAsync(CancellationToken.None);

        FakeLogRecord warning = logger.Collector.GetSnapshot()[0];

        Assert.Equal(LogLevel.Warning, warning.Level);
        Assert.Equal("Notification access is Denied; allow it in Windows privacy settings", warning.Message);
    }

    [Fact]
    public async Task KeepsRelayingAfterAReadFails()
    {
        source.Throws(new InvalidOperationException("The notification list is not ready"));
        source.Returns(() => ToastOf(Buy));
        using SignalRelayWorker worker = Worker();

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(() => desk.Orders.Count > 0, () => clock.Advance(options.PollInterval));
        await worker.StopAsync(CancellationToken.None);

        Assert.Contains(logger.Collector.GetSnapshot(), record => record.Level == LogLevel.Error && record.Message == "Relay failed");
        Assert.Equal(Buy, Assert.Single(desk.Orders).Body);
    }

    [Fact]
    public void BeatsAtMostOnceInTenSeconds()
    {
        SignalRelayWorker worker = Worker(HeartbeatPath);

        worker.Beat();
        clock.Advance(TimeSpan.FromSeconds(9.9));
        worker.Beat();
        DateTime first = File.GetLastWriteTimeUtc(HeartbeatPath);
        clock.Advance(TimeSpan.FromSeconds(0.1));
        worker.Beat();

        Assert.Equal(Now.UtcDateTime, first);
        Assert.Equal(Now.AddSeconds(10).UtcDateTime, File.GetLastWriteTimeUtc(HeartbeatPath));
    }

    [Fact]
    public void WritesNoHeartbeatWithoutAPath()
    {
        Worker().Beat();

        Assert.Empty(Directory.EnumerateFileSystemEntries(folder));
        Assert.Equal(0, logger.Collector.Count);
    }

    [Fact]
    public void TakesABlankPathAsNoHeartbeat()
    {
        Worker("  ").Beat();

        Assert.Equal(0, logger.Collector.Count);
    }

    [Fact]
    public void WarnsInsteadOfFailingOnAPathThatCannotBeAFile()
    {
        Worker("bad\0name.heartbeat").Beat();

        Assert.StartsWith("Could not write the heartbeat file", logger.LatestRecord.Message, StringComparison.Ordinal);
    }

    [Fact]
    public void WarnsOnceWhileTheHeartbeatCannotBeWritten()
    {
        string missing = Path.Combine(folder, "missing", "notification-service.heartbeat");
        SignalRelayWorker worker = Worker(missing);

        worker.Beat();
        clock.Advance(SignalRelayWorker.HeartbeatInterval);
        worker.Beat();
        Directory.CreateDirectory(Path.GetDirectoryName(missing)!);
        clock.Advance(SignalRelayWorker.HeartbeatInterval);
        worker.Beat();
        Directory.Delete(Path.GetDirectoryName(missing)!, recursive: true);
        clock.Advance(SignalRelayWorker.HeartbeatInterval);
        worker.Beat();

        IEnumerable<FakeLogRecord> warnings = logger.Collector.GetSnapshot()
            .Where(record => record.Message.StartsWith("Could not write the heartbeat file", StringComparison.Ordinal));

        Assert.Equal(2, warnings.Count());
    }

    [Fact]
    public async Task BeatsAfterAReadFails()
    {
        source.Throws(new InvalidOperationException("The notification list is not ready"));
        using SignalRelayWorker worker = Worker(HeartbeatPath);

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(() => File.Exists(HeartbeatPath), () => clock.Advance(options.PollInterval));
        await worker.StopAsync(CancellationToken.None);

        Assert.Contains(logger.Collector.GetSnapshot(), record => record.Message == "Relay failed");
    }

    [Fact]
    public async Task DoesNotBeatWhileAReadDoesNotEnd()
    {
        source.Pending = new TaskCompletionSource<Toast?>().Task;
        using SignalRelayWorker worker = Worker(HeartbeatPath);

        await worker.StartAsync(CancellationToken.None);
        await Eventually.Until(() => source.Reads > 0, () => clock.Advance(options.PollInterval));
        clock.Advance(TimeSpan.FromSeconds(30));
        await Task.Delay(100);

        Assert.False(File.Exists(HeartbeatPath));
        Assert.Equal(1, source.Reads);
    }
}
