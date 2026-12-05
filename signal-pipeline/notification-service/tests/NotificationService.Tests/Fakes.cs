using System.Net;
using Windows.UI.Notifications.Management;

namespace NotificationService.Tests;

/// <summary>Stands in for the Windows notification list. Each read takes the next planned answer,
/// and reads after the last one find no toast.</summary>
internal sealed class FakeToastSource : IToastSource
{
    private readonly Queue<Func<Toast?>> answers = new();

    public UserNotificationListenerAccessStatus AccessStatus { get; set; } = UserNotificationListenerAccessStatus.Allowed;

    public int Reads { get; private set; }

    public void Returns(Func<Toast?> toast) => answers.Enqueue(toast);

    public void Throws(Exception exception) => answers.Enqueue(() => throw exception);

    /// <summary>When set, every read waits for this task, which stands for a read that never ends.</summary>
    public Task<Toast?>? Pending { get; set; }

    public Task<Toast?> ReadLatestAsync()
    {
        Reads++;

        return Pending ?? Task.FromResult(answers.TryDequeue(out Func<Toast?>? answer) ? answer() : null);
    }
}

/// <summary>Stands in for the trading desk. It records each order and answers with the given
/// status, or fails with the given exception before it answers.</summary>
internal sealed class FakeDesk : HttpMessageHandler
{
    public HttpStatusCode Status { get; set; } = HttpStatusCode.OK;

    public Exception? Failure { get; set; }

    /// <summary>How long the desk takes before it answers, in real time.</summary>
    public TimeSpan Delay { get; set; } = TimeSpan.Zero;

    public List<(Uri? Url, string Body)> Orders { get; } = [];

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        await Task.Delay(Delay, cancellationToken);

        if (Failure is not null)
        {
            throw Failure;
        }

        string body = await request.Content!.ReadAsStringAsync(cancellationToken);

        lock (Orders)
        {
            Orders.Add((request.RequestUri, body));
        }

        return new HttpResponseMessage(Status);
    }
}

internal static class Eventually
{
    /// <summary>Takes a step, such as moving the fake clock on, until the condition holds. The
    /// worker runs on its own thread, so each step leaves it a moment to catch up.</summary>
    public static async Task Until(Func<bool> condition, Action step)
    {
        DateTime deadline = DateTime.UtcNow.AddSeconds(5);

        while (!condition())
        {
            if (DateTime.UtcNow > deadline)
            {
                throw new TimeoutException("The condition did not hold within 5 s");
            }

            step();
            await Task.Delay(10);
        }
    }
}
