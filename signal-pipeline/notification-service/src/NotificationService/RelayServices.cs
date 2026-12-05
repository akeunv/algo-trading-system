using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace NotificationService;

public static class RelayServices
{
    /// <summary>Registers the relay: its settings from the Relay section, the toast source, the
    /// filter, the order client and the worker that ties them together.</summary>
    public static IServiceCollection AddSignalRelay(this IServiceCollection services, IConfiguration configuration)
    {
        services.AddOptions<RelayOptions>()
            .Bind(configuration.GetSection(RelayOptions.Section))
            .ValidateOnStart();
        services.AddSingleton<IValidateOptions<RelayOptions>, RelayOptionsValidator>();

        services.AddSingleton(TimeProvider.System);
        services.AddSingleton<IToastSource, ToastReader>();
        services.AddSingleton(provider =>
        {
            RelayOptions relay = provider.GetRequiredService<IOptions<RelayOptions>>().Value;
            return new ToastFilter(relay.SourcePackage, relay.FreshnessWindow, provider.GetRequiredService<TimeProvider>());
        });

        services.AddHttpClient<OrderClient>((provider, http) =>
        {
            RelayOptions relay = provider.GetRequiredService<IOptions<RelayOptions>>().Value;
            http.BaseAddress = relay.BackendUrl;
            http.Timeout = relay.Timeout;
        });

        services.AddHostedService<SignalRelayWorker>();

        return services;
    }

    /// <summary>Reports every setting that is wrong at once, each by its name.</summary>
    private sealed class RelayOptionsValidator : IValidateOptions<RelayOptions>
    {
        public ValidateOptionsResult Validate(string? name, RelayOptions options)
        {
            IReadOnlyList<string> problems = options.Problems();

            return problems.Count == 0 ? ValidateOptionsResult.Success : ValidateOptionsResult.Fail(problems);
        }
    }
}
