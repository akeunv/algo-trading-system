namespace NotificationService.Tests;

public class RelayOptionsTests
{
    [Fact]
    public void NamesNoSourceAppByDefault()
    {
        RelayOptions options = new();

        Assert.Equal("", options.SourcePackage);
        Assert.False(options.IsValid());
    }

    [Fact]
    public void IsValidOnceTheSourceAppIsSet()
    {
        RelayOptions options = new() { SourcePackage = "Example.SignalApp_0000000000000" };

        Assert.True(options.IsValid());
    }

    [Fact]
    public void WaitsFiveSecondsForTheDeskByDefault()
    {
        Assert.Equal(TimeSpan.FromSeconds(5), new RelayOptions().Timeout);
    }

    [Fact]
    public void WritesNoHeartbeatFileByDefault()
    {
        Assert.Null(new RelayOptions().HeartbeatPath);
    }
}
