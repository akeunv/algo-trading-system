using System.Net;

namespace NotificationService.Tests;

public class OrderClientTests
{
    [Fact]
    public async Task PostsSignalToOrderEndpointWithPascalCaseKeys()
    {
        var handler = new RecordingHandler(HttpStatusCode.OK, "Strategy: BOH | Direction: BUY");
        var client = new OrderClient(new HttpClient(handler) { BaseAddress = new Uri("http://127.0.0.1:5000") });

        await client.SendAsync(new TradingSignal("BOH", "BUY"));

        Assert.Equal(HttpMethod.Post, handler.Request?.Method);
        Assert.Equal("http://127.0.0.1:5000/order", handler.Request?.RequestUri?.ToString());
        Assert.Equal("""{"Strategy":"BOH","Direction":"BUY"}""", handler.Body);
    }

    [Fact]
    public async Task PostsThePriceWhenTheSignalHasOne()
    {
        var handler = new RecordingHandler(HttpStatusCode.OK, "");
        var client = new OrderClient(new HttpClient(handler) { BaseAddress = new Uri("http://127.0.0.1:5000") });

        await client.SendAsync(new TradingSignal("BOH", "BUY", 2345.67m));

        Assert.Equal("""{"Strategy":"BOH","Direction":"BUY","Price":2345.67}""", handler.Body);
    }

    [Fact]
    public async Task ThrowsWhenBackendFails()
    {
        var handler = new RecordingHandler(HttpStatusCode.InternalServerError, "");
        var client = new OrderClient(new HttpClient(handler) { BaseAddress = new Uri("http://127.0.0.1:5000") });

        await Assert.ThrowsAsync<HttpRequestException>(() => client.SendAsync(new TradingSignal("BOH", "BUY")));
    }

    private sealed class RecordingHandler(HttpStatusCode status, string reply) : HttpMessageHandler
    {
        public HttpRequestMessage? Request { get; private set; }

        public string? Body { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Request = request;
            Body = request.Content is null ? null : await request.Content.ReadAsStringAsync(cancellationToken);

            return new HttpResponseMessage(status) { Content = new StringContent(reply) };
        }
    }
}
