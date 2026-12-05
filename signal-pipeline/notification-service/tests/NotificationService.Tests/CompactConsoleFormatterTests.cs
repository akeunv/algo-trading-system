using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;

namespace NotificationService.Tests;

public class CompactConsoleFormatterTests
{
    private readonly CompactConsoleFormatter formatter = new(new FixedClock(new DateTimeOffset(2026, 1, 5, 9, 30, 1, 250, TimeSpan.Zero)));

    [Fact]
    public void WritesTimeLevelAndMessageOnOneLine()
    {
        Assert.Equal("01-05 09:30:01.250 info  Sent MALC BUY" + Environment.NewLine, Format(LogLevel.Information, "Sent MALC BUY"));
    }

    [Theory]
    [InlineData(LogLevel.Trace, "trce")]
    [InlineData(LogLevel.Debug, "dbug")]
    [InlineData(LogLevel.Warning, "warn")]
    [InlineData(LogLevel.Error, "fail")]
    [InlineData(LogLevel.Critical, "crit")]
    public void UsesFourLetterLevelNames(LogLevel level, string name)
    {
        Assert.StartsWith($"01-05 09:30:01.250 {name}  ", Format(level, "message"));
    }

    [Fact]
    public void WritesTheExceptionBelowTheMessage()
    {
        string[] lines = Format(LogLevel.Error, "Relay failed", new InvalidOperationException("boom")).Split(Environment.NewLine);

        Assert.Equal("01-05 09:30:01.250 fail  Relay failed", lines[0]);
        Assert.StartsWith("System.InvalidOperationException: boom", lines[1]);
    }

    private string Format(LogLevel level, string message, Exception? exception = null)
    {
        using var writer = new StringWriter();
        var entry = new LogEntry<string>(level, "Category", new EventId(0), message, exception, (state, _) => state);

        formatter.Write(entry, null, writer);

        return writer.ToString();
    }

    private sealed class FixedClock(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;

        public override TimeZoneInfo LocalTimeZone => TimeZoneInfo.Utc;
    }
}
