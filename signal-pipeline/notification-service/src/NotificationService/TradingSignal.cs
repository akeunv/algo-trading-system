using System.Text.Json.Serialization;

namespace NotificationService;

public sealed record TradingSignal(
    string Strategy,
    string Direction,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] decimal? Price = null);
