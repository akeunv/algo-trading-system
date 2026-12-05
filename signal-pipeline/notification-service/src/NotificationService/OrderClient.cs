using System.Net.Http.Json;
using System.Text.Json;

namespace NotificationService;

public sealed class OrderClient(HttpClient http)
{
    public async Task SendAsync(TradingSignal signal, CancellationToken cancellationToken = default)
    {
        using HttpResponseMessage response = await http.PostAsJsonAsync("order", signal, JsonSerializerOptions.Default, cancellationToken);

        response.EnsureSuccessStatusCode();
    }
}
