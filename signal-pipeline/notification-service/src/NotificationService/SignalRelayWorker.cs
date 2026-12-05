using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Windows.UI.Notifications.Management;

namespace NotificationService;

public sealed class SignalRelayWorker(
    IToastSource reader,
    ToastFilter filter,
    OrderClient orders,
    TimeProvider clock,
    IOptions<RelayOptions> options,
    ILogger<SignalRelayWorker> logger) : BackgroundService
{
    internal static readonly TimeSpan HeartbeatInterval = TimeSpan.FromSeconds(10);

    private DateTimeOffset? lastBeat;

    private bool beatFailing;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        if (reader.AccessStatus != UserNotificationListenerAccessStatus.Allowed)
        {
            logger.LogWarning("Notification access is {Status}; allow it in Windows privacy settings", reader.AccessStatus);
        }

        logger.LogInformation("Relaying {Package} signals to {Backend}", options.Value.SourcePackage, options.Value.BackendUrl.Authority);

        using var timer = new PeriodicTimer(options.Value.PollInterval, clock);

        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await RelayLatestAsync(stoppingToken);
            }
            catch (Exception exception) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(exception, "Relay failed");
            }
            finally
            {
                Beat();
            }
        }
    }

    /// <summary>Moves the modified time of the heartbeat file to now, making the file when it is
    /// missing. It writes at most once in the heartbeat interval, and a failure is logged once,
    /// and again only after a write has worked in between.</summary>
    internal void Beat()
    {
        string? path = options.Value.HeartbeatPath;
        DateTimeOffset now = clock.GetUtcNow();

        if (string.IsNullOrWhiteSpace(path) || now - lastBeat < HeartbeatInterval)
        {
            return;
        }

        lastBeat = now;

        try
        {
            File.AppendAllText(path, "");
            File.SetLastWriteTimeUtc(path, now.UtcDateTime);
            beatFailing = false;
        }
        catch (Exception exception) when (
            exception is IOException or UnauthorizedAccessException or ArgumentException)
        {
            if (!beatFailing)
            {
                logger.LogWarning("Could not write the heartbeat file {Path}: {Reason}", path, exception.Message);
            }

            beatFailing = true;
        }
    }

    internal async Task RelayLatestAsync(CancellationToken cancellationToken)
    {
        Toast? toast = await reader.ReadLatestAsync();

        if (toast is null || !filter.TryAccept(toast))
        {
            return;
        }

        if (!SignalParser.TryParse(toast.Body, out TradingSignal? signal))
        {
            logger.LogInformation("Ignored a non-signal alert: \"{Body}\"", toast.Body.ReplaceLineEndings(" "));
            return;
        }

        try
        {
            await orders.SendAsync(signal, cancellationToken);
        }
        catch (Exception exception) when (
            exception is HttpRequestException or TaskCanceledException && !cancellationToken.IsCancellationRequested)
        {
            string reason = exception is TaskCanceledException
                ? $"no response within {options.Value.Timeout.TotalSeconds:0.###} s"
                : exception.GetBaseException().Message;

            logger.LogWarning("Could not send {Strategy} {Direction} to the desk: {Reason}", signal.Strategy, signal.Direction, reason);
            return;
        }

        double delay = (clock.GetUtcNow() - toast.CreatedAt).TotalSeconds;

        if (signal.Price is null)
        {
            logger.LogInformation(
                "Sent {Strategy} {Direction}, {Delay:0.00} s after the alert",
                signal.Strategy,
                signal.Direction,
                delay);
            return;
        }

        logger.LogInformation(
            "Sent {Strategy} {Direction} at {Price}, {Delay:0.00} s after the alert",
            signal.Strategy,
            signal.Direction,
            signal.Price,
            delay);
    }
}
