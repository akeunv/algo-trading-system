using System.Diagnostics.CodeAnalysis;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace NotificationService;

public static class SignalParser
{
    private static readonly JsonSerializerOptions Options = new()
    {
        PropertyNameCaseInsensitive = true,
        NumberHandling = JsonNumberHandling.AllowReadingFromString,
    };

    public static bool TryParse(string text, [NotNullWhen(true)] out TradingSignal? signal)
    {
        signal = null;

        try
        {
            TradingSignal? parsed = JsonSerializer.Deserialize<TradingSignal>(text, Options);

            if (string.IsNullOrWhiteSpace(parsed?.Strategy) || string.IsNullOrWhiteSpace(parsed.Direction))
            {
                return false;
            }

            signal = parsed;
            return true;
        }
        catch (JsonException)
        {
            return false;
        }
    }
}
