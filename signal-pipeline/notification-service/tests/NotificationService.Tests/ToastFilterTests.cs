namespace NotificationService.Tests;

public class ToastFilterTests
{
    private static readonly DateTimeOffset Now = new(2026, 1, 5, 9, 30, 0, TimeSpan.Zero);

    private const string Source = "Example.SignalApp_0000000000000";

    private static readonly TimeSpan Window = TimeSpan.FromSeconds(5);

    private readonly ToastFilter filter = new(Source, Window, new FixedClock(Now));

    private static Toast ToastOf(uint id, string package = Source, TimeSpan? age = null)
        => new(id, package, Now - (age ?? TimeSpan.Zero), ["Alert", "{}"]);

    [Fact]
    public void AcceptsFreshToastFromSourcePackage()
    {
        Assert.True(filter.TryAccept(ToastOf(1)));
    }

    [Fact]
    public void RejectsToastFromOtherPackage()
    {
        Assert.False(filter.TryAccept(ToastOf(1, package: "Contoso.Mail_8wekyb3d8bbwe")));
    }

    [Fact]
    public void RejectsSameToastTwice()
    {
        filter.TryAccept(ToastOf(1));

        Assert.False(filter.TryAccept(ToastOf(1)));
    }

    [Fact]
    public void AcceptsNextToastAfterOne()
    {
        filter.TryAccept(ToastOf(1));

        Assert.True(filter.TryAccept(ToastOf(2)));
    }

    [Fact]
    public void RejectsAnEarlierToastOnceALaterOneWasAccepted()
    {
        filter.TryAccept(ToastOf(1, age: TimeSpan.FromSeconds(1)));
        filter.TryAccept(ToastOf(2));

        Assert.False(filter.TryAccept(ToastOf(1, age: TimeSpan.FromSeconds(1))));
    }

    [Fact]
    public void AcceptsToastAtWindowEdge()
    {
        Assert.True(filter.TryAccept(ToastOf(1, age: Window)));
    }

    [Fact]
    public void RejectsToastOlderThanWindow()
    {
        Assert.False(filter.TryAccept(ToastOf(1, age: Window + TimeSpan.FromMilliseconds(1))));
    }

    [Fact]
    public void RejectedToastDoesNotBlockSameIdLater()
    {
        filter.TryAccept(ToastOf(1, package: "Contoso.Mail_8wekyb3d8bbwe"));

        Assert.True(filter.TryAccept(ToastOf(1)));
    }

    private sealed class FixedClock(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }
}
