using System.Net;
using System.Text.Json.Nodes;

namespace NotificationService.Tests;

public class ContractTests
{
    public static TheoryData<string> Cases()
    {
        TheoryData<string> names = [];

        foreach (JsonNode? node in Load())
        {
            names.Add(node!["name"]!.GetValue<string>());
        }

        return names;
    }

    [Theory]
    [MemberData(nameof(Cases))]
    public async Task NotificationBecomesTheAgreedRequest(string name)
    {
        JsonNode contract = Load().Single(node => node!["name"]!.GetValue<string>() == name)!;
        string notification = contract["notification"]!.GetValue<string>();
        JsonNode? request = contract["request"];

        bool parsed = SignalParser.TryParse(notification, out TradingSignal? signal);

        if (request is null)
        {
            Assert.False(parsed);
            return;
        }

        Assert.True(parsed);

        var handler = new CapturingHandler();
        var client = new OrderClient(new HttpClient(handler) { BaseAddress = new Uri("http://127.0.0.1:5000") });

        await client.SendAsync(signal!);

        Assert.True(JsonNode.DeepEquals(request, JsonNode.Parse(handler.Body!)), handler.Body);
    }

    private static JsonArray Load()
    {
        return JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "signals.json")))!.AsArray();
    }

    private sealed class CapturingHandler : HttpMessageHandler
    {
        public string? Body { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Body = request.Content is null ? null : await request.Content.ReadAsStringAsync(cancellationToken);

            return new HttpResponseMessage(HttpStatusCode.OK);
        }
    }
}
