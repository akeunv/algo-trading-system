namespace NotificationService;

public sealed class RelayOptions
{
    public const string Section = "Relay";

    /// <summary>The package family name of the app whose notifications carry the signals. There is
    /// no default: the service relays only for an app that it has been told about.</summary>
    public string SourcePackage { get; init; } = "";

    public Uri BackendUrl { get; init; } = new("http://127.0.0.1:5000");

    public TimeSpan PollInterval { get; init; } = TimeSpan.FromMilliseconds(100);

    public TimeSpan FreshnessWindow { get; init; } = TimeSpan.FromSeconds(5);

    /// <summary>How long the service waits for the desk's response before it gives the signal up.
    /// The default matches the signal service's desk.timeout.</summary>
    public TimeSpan Timeout { get; init; } = TimeSpan.FromSeconds(5);

    /// <summary>A file whose modified time the service moves on after each look at the notification
    /// list, at most every ten seconds, so that the supervisor script can tell that it still runs.
    /// There is none by default.</summary>
    public string? HeartbeatPath { get; init; }

    public bool IsValid() => Problems().Count == 0;

    /// <summary>One message for each setting that is missing or out of range, naming the setting as
    /// it is written in the configuration.</summary>
    public IReadOnlyList<string> Problems()
    {
        List<string> problems = [];

        if (string.IsNullOrWhiteSpace(SourcePackage))
        {
            problems.Add("Relay:SourcePackage is not set; set it to the package family name of the app whose notifications carry the signals");
        }

        if (!BackendUrl.IsAbsoluteUri)
        {
            problems.Add("Relay:BackendUrl must be an absolute address, such as http://127.0.0.1:5000");
        }

        AddIfNotAboveZero(problems, nameof(PollInterval), PollInterval);
        AddIfNotAboveZero(problems, nameof(FreshnessWindow), FreshnessWindow);
        AddIfNotAboveZero(problems, nameof(Timeout), Timeout);

        return problems;
    }

    private static void AddIfNotAboveZero(List<string> problems, string name, TimeSpan value)
    {
        if (value <= TimeSpan.Zero)
        {
            problems.Add($"Relay:{name} must be above zero, such as 00:00:05 for five seconds");
        }
    }
}
