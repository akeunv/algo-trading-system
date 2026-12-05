namespace NotificationService.Tests;

public class SignalParserTests
{
    [Theory]
    [InlineData("""{"Strategy": "BOH", "Direction": "BUY"}""")]
    [InlineData("""{"strategy": "BOH", "direction": "BUY"}""")]
    public void ParsesSignalIgnoringPropertyCase(string text)
    {
        Assert.True(SignalParser.TryParse(text, out TradingSignal? signal));
        Assert.Equal(new TradingSignal("BOH", "BUY"), signal);
    }

    [Theory]
    [InlineData("""{"Strategy": "BOH", "Direction": "BUY", "Price": 2345.67}""")]
    [InlineData("""{"Strategy": "BOH", "Direction": "BUY", "Price": "2345.67"}""")]
    public void ParsesThePrice(string text)
    {
        Assert.True(SignalParser.TryParse(text, out TradingSignal? signal));
        Assert.Equal(2345.67m, signal.Price);
    }

    [Theory]
    [InlineData("")]
    [InlineData("Price crossed 2400")]
    [InlineData("""{"Strategy": "BOH"}""")]
    [InlineData("""{"Strategy": "", "Direction": "BUY"}""")]
    [InlineData("null")]
    public void RejectsTextThatIsNotASignal(string text)
    {
        Assert.False(SignalParser.TryParse(text, out _));
    }

    [Fact]
    public void ToastBodySkipsTitleLine()
    {
        Toast toast = new(1, "Example.SignalApp_0000000000000", DateTimeOffset.UnixEpoch, ["Alert: BOH", "{\"Strategy\":", "\"BOH\"}"]);

        Assert.Equal("{\"Strategy\":\n\"BOH\"}", toast.Body);
    }
}
