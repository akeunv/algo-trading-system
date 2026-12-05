# Example definition for Start_Pipeline.ps1 -pipeline: two desks, each trading one symbol.
#
# Copy this file to pipeline.psd1 (git-ignored) and change it. Url is the only place that sets
# where a desk listens: the supervisor gives the desk its host and port, and each of its signal
# services the desk's address, over server.host, server.port and desk.url in the settings files.
# Url needs http, a loopback host (localhost, 127.0.0.1 or ::1) and a port. Relative paths are taken
# from the folder of the service that reads the file, and Config and Strategies that are left out
# mean config.toml and strategies.toml there. Names use lowercase letters and digits only.
#
# Each desk needs its own settings file, because two desks with one settings file would trade the
# same symbol in the same account. Two signal services with the same settings file must not list
# the same strategy. Environment variables apply to every desk or every signal service alike; the
# supervisor refuses to start while MT5_SYMBOL, SIGNAL_MT5_SYMBOL or SIGNAL_BYBIT_SYMBOL is set.
@{
    Desks = @(
        @{
            Name    = "gold"
            Url     = "http://127.0.0.1:5000"
            Sources = @(
                @{ Kind = "signal-service"; Name = "main" }
            )
        },
        @{
            Name       = "silver"
            Url        = "http://127.0.0.1:5001"
            Config     = "config.silver.toml"
            Strategies = "strategies.silver.toml"
            Sources    = @(
                @{ Kind = "signal-service"; Name = "main"; Config = "config.silver.toml"; Strategies = "strategies.silver.toml" }
            )
        }
    )
}
