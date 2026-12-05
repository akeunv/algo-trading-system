# Operations

English | [한국어](operations.ko.md)

This document describes how to run the signal pipeline from day to day: what it needs, how to set it
up, how to start and stop it, how to check that it is working, and what to do when it is not. With
the default settings, the signal service reads candles from a MetaTrader 5 terminal, the trading
desk turns the signals of the service into orders in the same terminal, and everything runs on one
Windows machine, in the session of the user who is signed in.

The notification service is an optional second signal source, a process that sends signals to the
desk. This document covers only what changes when the notification service is used.
[What it needs](#what-it-needs) describes the tools, the app and the permission that the
notification service needs, [Starting and stopping](#starting-and-stopping) how `Start_Pipeline.ps1`
is told to run it, [Checking that it works](#checking-that-it-works) where its log is, and
[When something goes wrong](#when-something-goes-wrong) what to check when it sends nothing.
[Setting up in the notification service README](../signal-pipeline/notification-service/README.md#setting-up)
describes its own setup. The MetaTrader 5 tools run inside the terminal and are not part of the
pipeline, and the [MetaTrader 5 tools README](../mt5-tools/README.md) describes them.

## What it needs

The default pipeline needs three things on the machine:

- Windows 10 or 11
- A MetaTrader 5 terminal, installed and signed in to the trading account
- Python 3.11 or newer for the signal service and the trading desk

When the machine has more than one MetaTrader 5 terminal, name the terminal with `mt5.path` in the
settings of both the desk and the signal service, the same `terminal64.exe` in both. Without it,
the desk and the signal service can start the terminal that the `MetaTrader5` package finds first,
which can be the terminal of another broker.

The notification service, when it is chosen, needs three more things: the .NET 10 SDK, a desktop
app, called the source app, that is installed as a package and shows each signal in a Windows
notification, and permission from Windows to read notifications.
[Setting up in the notification service README](../signal-pipeline/notification-service/README.md#setting-up)
explains each of them.

The local check with `Test_Pipeline.ps1`, which is described under [Setting up](#setting-up), needs
more tools than the pipeline itself, because it runs the same checks as CI on every part of the
repository. These tools are the .NET 10 SDK, clang-format, gitleaks, and the PSScriptAnalyzer and
Pester modules of PowerShell. [Setting up in Testing and CI](testing.md#setting-up) describes how to
install them and which checks use them.

## Setting up

All commands in this document are run from the repository root. The signal service and the trading
desk each have their own virtual environment, in a `.venv` folder inside the folder of the service,
and `Start_Pipeline.ps1` looks for the environments there. The commands below create both
environments and copy the example settings. The signal service is installed with the `bybit` extra,
an optional group of packages, even when the signal service does not read its candles from Bybit.
The reason is the type check: mypy, a development tool that the commands also install, checks the
code that reads Bybit too, and this code needs the `websockets` package of the `bybit` extra:

```powershell
cd signal-pipeline\signal-service
python -m venv .venv
.venv\Scripts\pip install -e ".[dev,bybit]"
copy config.example.toml config.toml

cd ..\trading-desk
python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"
copy config.example.toml config.toml
cd ..\..
```

Each `config.toml` holds the settings of one service, and git ignores both files. The signal
service's file sets the market data source in `feed.kind`. The signal service reads the source
through a feed, the part of the service that reads candles from one kind of source. The example file
of the signal service chooses the terminal, `mt5`, and for this source the example file also sets
the symbol in `mt5.symbol` and the path of the terminal in `mt5.path`. The desk's file sets the
account number, the server name and the symbol to trade. The desk's file holds no password, because
the terminal keeps the login.
[Configuration and secrets](security-design.md#configuration-and-secrets) in the security design
describes how the account details are kept out of the code and out of git. Each setting can also be
given by an environment variable, as
[Settings](../signal-pipeline/signal-service/README.md#settings) in the signal service README and
[Configuration](../signal-pipeline/trading-desk/README.md#configuration) in the trading desk README
list.

The desk trades the symbol in its own `mt5.symbol` setting. A signal carries a strategy, a direction
and a price, but no symbol. When the signal service reads the same terminal, the `mt5.symbol`
settings of the two services normally name the same symbol. With another market data source, such
as Bybit, the signal service reads the symbol in that source's own setting, such as `bybit.symbol`,
and both the symbol name and the prices can differ from the desk's.

Before each entry, the desk compares the price in the signal with the broker's current price. When
the two prices differ by more than `trading.max_price_deviation` percent of the broker's current
price, 0.01 percent by default, the desk skips the signal. The prices of another market data source,
such as Bybit, can differ from the broker's prices, so with such a source the desk can skip a signal
that it would trade with the terminal as the source.
[Configuration](../signal-pipeline/trading-desk/README.md#configuration) in the trading desk README
describes this setting of the desk's file.

The signal service and the desk also each have their own strategy table, and a new strategy needs an
entry in both tables.
[`signal-service/strategies.toml`](../signal-pipeline/signal-service/strategies.toml) lists the
strategies that run and their inputs.
[`trading-desk/strategies.toml`](../signal-pipeline/trading-desk/strategies.toml) lists the
strategies that may trade, with their volume, directions, take profit and stop loss. The desk logs
and ignores a signal from a strategy that its table does not have.
[The signal pipeline](architecture.md#the-signal-pipeline) in Architecture describes how the two
tables divide the rules and how a test checks that they agree.

The signal service and the desk read their files only when they start, so a change to a file takes
effect after the service that reads the file restarts. Restarting the pipeline, as described in
[Starting and stopping](#starting-and-stopping), restarts both services.

The desk listens on `127.0.0.1:5000` by default. To use another port, change the port in every place
that refers to it:

- `server.port` (or `TRADING_DESK_PORT`) for the desk itself
- `desk.url` (or `SIGNAL_DESK_URL`) for the signal service, which sends the signals there
- the `-health_url` parameter of `Start_Pipeline.ps1`, which checks the desk's health there
- `Relay:BackendUrl` (or `Relay__BackendUrl`) for the notification service, when it is used

With a definition file, the `Url` of each desk takes the place of all four, as
[Running more than one desk](#running-more-than-one-desk) describes.

Before the first start, and after a change to the code or to a strategy table, run
`Test_Pipeline.ps1`. It runs the same checks as CI on the local machine. The checks include the
`strategies.toml` of the desk and of the signal service, but not the settings files such as
`config.toml`:

```powershell
.\scripts\Test_Pipeline.ps1
```

## Starting and stopping

To run the pipeline in a console window, start the supervisor, `Start_Pipeline.ps1`, which starts
the other processes and keeps them running:

```powershell
.\scripts\Start_Pipeline.ps1
```

The supervisor starts the desk first and the signal service second, and then checks every 5 seconds
that its processes are still running. A process that stops is started again after 5 seconds. The
supervisor keeps a delay for each process: each time the process stops again within five minutes of
its start, its delay doubles, up to a minute. Once the process has stayed up for five minutes, its
delay returns to 5 seconds.

The `-sources` parameter chooses the signal sources, the processes that send signals to the desk.
The signal service is the default, and the notification service can run instead of the signal
service or beside it:

```powershell
.\scripts\Start_Pipeline.ps1 -sources signal-service, notification-service
```

### Desk health check

Every 30 seconds, the supervisor also asks the desk's `/health` endpoint whether the desk can trade.
The desk returns `200` when the terminal is connected, signed in and allowed to trade automatically,
and otherwise `503` with the reason. A `503` raises an alert, as [Alerts](#alerts) describes, but
leaves the desk running, because a restart would not fix any of these reasons. When the desk gives
no response within 5 seconds, the check counts as missed, and after three missed checks in a row the
supervisor treats the desk as hung, raises an alert and restarts the desk. The 5 seconds are the
default of the `-health_timeout_seconds` parameter. The supervisor asks the desks one after another
and does nothing else while it waits for a response. So at each health check, every desk that gives
no response holds up the supervisor for up to 5 seconds, and a process that exits in that time is
started again that much later. The supervisor also raises an alert when one process restarts three
times within ten minutes.

### Heartbeat files

Every 30 seconds, the supervisor also checks that each signal source is still going, through a
heartbeat file. While a signal source runs, it updates the modified time of its heartbeat file about
every 10 seconds, and each update is a heartbeat. The signal service has one runner for each candle
length, which reads the candles of that length and runs the strategies on them. The service updates
the heartbeat file only while every runner is waiting for its next candle or working on a candle, so
one runner that is held up, as by a call that does not return, stops the updates. The
notification service updates the file after each read of the notifications. When the file of a
source has gone without an update for more than 180 seconds, the supervisor treats the source as
stuck, raises an alert and restarts that source alone. The time counts from the last update, or
from the start of the source when the file has not been updated since that start. A call that never
returns, such as a call to the terminal that hangs, stops the heartbeat in this way. The 180 seconds
are the default of the `-stall_seconds` parameter. The supervisor names the file,
`logs\<process name>.heartbeat`, to each source at its start. The desk has no heartbeat file,
because the health check covers the desk.

The heartbeat shows that a source keeps going, but not that market data or notifications arrive. So
a source keeps its heartbeat and is not restarted when no candles come from Bybit, when the broker
connection of the terminal dropped, or when Windows does not allow the notification service to read
notifications. In the other direction, a strategy that works on one candle for longer than the 180
seconds stops the heartbeat although nothing is wrong, so the supervisor restarts its source. For
such a strategy, raise `-stall_seconds`, from 60 up to 86400 seconds. `Start_Pipeline.ps1` and
`Register_Pipeline_Task.ps1` both take this parameter. With the defaults, the supervisor notices a
stuck source at most about 210 seconds after its last heartbeat: the limit and one check period. A
candle that closes while the source restarts gives no signal.

### Alerts

Each alert is shown as a Windows notification on the machine and written to `supervisor.log` as an
`ALERT` line. An alert is raised once and is not repeated while the same problem lasts. When the
desk can trade again, another notification says that the desk is ready to trade. When a stuck source
updates its heartbeat file again after its restart, a notification says that the source is running
again. The times and counts above are defaults, and each of them, like the address of the
health check, is a parameter of the supervisor. `Get-Help .\scripts\Start_Pipeline.ps1 -Full`
describes all the parameters.

When a check before the start fails, such as the check of a definition file that
[Running more than one desk](#running-more-than-one-desk) describes, or when the build of the
notification service fails, the supervisor exits without starting any process. It shows a
notification titled `Pipeline did not start`, whose text is `See supervisor.log.` followed by the
first line of the reason, and it writes the whole reason to `supervisor.log` on a
`Supervisor could not start` line. The notification is the way to learn of the failure when the
scheduled task runs the supervisor, because the task has no window. A desk or signal source that was
already running keeps running without the supervisor until the supervisor is started again.
[When something goes wrong](#when-something-goes-wrong) describes what to do.

The picture below comes from a test with a stand-in desk, a small program that answers the health
check in place of the desk. In this test, the stand-in desk first returned `503`, so the supervisor
raised an alert that the desk could not trade. The stand-in desk then stopped answering the health
check, so the supervisor restarted it, and it still did not answer after the restarts. Finally, the
stand-in desk answered `200` again, and the supervisor showed that the desk was ready to trade.
[Health check](../signal-pipeline/trading-desk/README.md#health-check) in the trading desk README
shows alerts from a real run on a demo account.

<p>
  <img src="images/alerts.png" alt="Alerts and a recovery notice from the supervisor in the Windows notification centre" width="300" height="488">
</p>

### Starting at sign-in

For everyday use, `Register_Pipeline_Task.ps1` registers the supervisor as a scheduled task that
starts when the user signs in. The script takes the same `-sources` and `-stall_seconds` parameters
as the supervisor and passes them on:

```powershell
.\scripts\Register_Pipeline_Task.ps1             # register the task
.\scripts\Register_Pipeline_Task.ps1 -unregister # remove it
```

The task is named `AlgoTradingPipeline`. It runs with normal user rights and has no time limit, and
Task Scheduler starts the task again if the supervisor itself stops with an error. To change the
signal sources later, run `Register_Pipeline_Task.ps1` again with the new list in `-sources`. The
task can also be started by hand:

```powershell
Start-ScheduledTask -TaskName AlgoTradingPipeline
```

Because the task starts when the user signs in, the pipeline runs only while that user is signed in
to Windows. After the machine restarts, the pipeline starts again when the user signs in, and
signing out stops it. Locking the screen does not stop the pipeline, because the session of the user
goes on while the screen is locked.

### Stopping

To stop the pipeline, use `Stop_Pipeline.ps1` rather than `Stop-ScheduledTask`, because stopping the
task ends only the supervisor. The desk and the signal sources would then keep running without the
supervisor: signals would still turn into orders, but nothing would restart a stopped process or
check the desk's health. `Stop_Pipeline.ps1` stops the task and the supervisor first, so that
nothing starts again, and then the desk and the signal sources. With `-WhatIf`, it only lists what
it would stop:

```powershell
.\scripts\Stop_Pipeline.ps1
.\scripts\Stop_Pipeline.ps1 -WhatIf
```

`Stop_Pipeline.ps1` stops the supervisor however it was started: by the scheduled task, or with
`.\scripts\Start_Pipeline.ps1` in a PowerShell console window. A supervisor started in a console
window runs inside the PowerShell process of that window, so stopping the supervisor closes the
window as well. To stop such a supervisor and keep the window, press Ctrl+C in that window instead
of running `Stop_Pipeline.ps1`.

When a supervisor in a console window keeps running after `Stop_Pipeline.ps1`, and the output of
`Stop_Pipeline.ps1` does not mention that supervisor, stop the supervisor with Ctrl+C in its
window. Its `supervisor.log` then mostly has a line that begins with
`Could not open the supervisor file`. This line means that the supervisor could not create its file
`supervisor-<process ID>.pid` in `<repo>\logs`, which is how `Stop_Pipeline.ps1` finds a
supervisor.

`Stop_Pipeline.ps1` does not stop a supervisor that runs in another program, such as the PowerShell
ISE. It warns with the name of the program and the process ID instead, and the supervisor is
stopped with Ctrl+C in that program. When any supervisor is still running after `Stop_Pipeline.ps1`
has done its work, `Stop_Pipeline.ps1` also warns that this supervisor will start the processes
that `Stop_Pipeline.ps1` has just stopped again. When `Stop_Pipeline.ps1` has stopped the scheduled
task or at least one process, it writes a line
about the stop to `supervisor.log`, and the line also names a supervisor that is still running.
`Stop_Pipeline.ps1` writes this line to the `supervisor.log` in its own `-log_dir`, `<repo>\logs`
by default. To have the line in the same log as the lines of the supervisor, give
`Stop_Pipeline.ps1` the same `-log_dir` as the supervisor.

Closing the MetaTrader 5 terminal does not stop the pipeline. A desk whose settings name the
terminal starts the terminal again, as
[When the terminal process ends](../signal-pipeline/trading-desk/README.md#when-the-terminal-process-ends)
in the trading desk README describes. To stop trading without stopping the pipeline, turn off the
Algo Trading button in the terminal.

### What stops or restarts

Processes of the pipeline stop or restart in the six cases below, and each case touches a different
set of processes. In every case, the desk does not close positions when it stops, so open positions
stay in the terminal.

| Case | What stops or restarts |
|---|---|
| Ctrl+C in the console of the supervisor | The supervisor and the processes that it started stop |
| `Stop_Pipeline.ps1` | The scheduled task, every supervisor, also one in a PowerShell console, whose console closes, and every desk and signal source of this repository stop |
| The supervisor starts | Every desk and signal source of this repository that is still running stops, whatever its arguments, such as one left over from an earlier run, so that no source runs twice and no signal is sent twice |
| A desk or a signal source exits by itself | That process alone restarts after its delay. The other processes keep running |
| A desk stops answering the health check | That desk alone restarts. The signal sources of the desk keep running |
| A signal source stops updating its heartbeat file | That source alone restarts. The desk keeps running |

### Building the notification service

When the notification service is chosen, the supervisor builds it with the Release configuration
before the start, when its program is missing or when a source file of the project, a `.cs` or
`.csproj` file, is newer than the program. So the code of the notification service needs no build
by hand after an update. When `-notification` names a program outside the Release output of the
project, the supervisor does not compare that program with the source files.

When the program is already there, the supervisor builds the notification service only after every
check of the start has passed. It first stops a notification service that is still running, because
the running program keeps its files open. A notification that arrives during the build is left out,
like one that arrives while the notification service is down. When the build fails, the supervisor
starts no process and shows the notification that the pipeline did not start, with a reason that
begins with `Building the notification service failed`. The whole reason in `supervisor.log` ends
with `any notification service that was still running has been stopped for the build`. So after
this notification, the notification service is stopped, and it runs again only when the supervisor
is started again.

### Running more than one desk

A desk trades the one symbol in its own settings file, and a signal carries no symbol. So each
symbol needs its own desk, and a signal service that sends its signals to that desk. A desk
identifies its positions by symbol and strategy name, so desks of different symbols can share one
terminal and one account. When `Start_Pipeline.ps1` is given a definition file with `-pipeline`, the
supervisor runs every desk in the file together with the signal sources of each desk.

The definition file is a PowerShell data file with one key, `Desks`, which lists the desks:

- Each desk needs a `Name`, a `Url` where the desk listens, and at least one signal source in
  `Sources`. The host of `Url` must be a loopback host, such as `127.0.0.1`, for the reasons that
  [No port open to the outside](security-design.md#no-port-open-to-the-outside) in the security
  design gives. `Config` and `Strategies` can name the settings file and the strategy file of the
  desk.
- Each source needs a `Kind`, either `signal-service` or `notification-service`, and a `Name`. A
  signal service can name its own `Config` and `Strategies`, and a notification service can add
  command-line options in `Arguments`.
- Names use lowercase letters and digits only.
- A relative path in `Config` or `Strategies` is taken from the folder of the service that reads the
  file, `signal-pipeline\trading-desk` or `signal-pipeline\signal-service`. When `Config` or
  `Strategies` is left out, the service reads `config.toml` or `strategies.toml` of that folder.

The example file, [`pipeline.example.psd1`](../scripts/pipeline.example.psd1), defines two desks:

```powershell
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
```

In the example, the desk `gold` and its signal service use the default files of their folders. For
the desk `silver` and its signal service, each of the two files below is made in both folders,
`signal-pipeline\trading-desk` and `signal-pipeline\signal-service`:

- `config.silver.toml` is a copy of the example settings file of the folder, and git ignores it.
  Both copies name the silver symbol, in the name that the broker uses, because the desk trades
  every signal that it receives in its own symbol.
- `strategies.silver.toml` is a copy of the `strategies.toml` of the folder, changed to the
  strategies and values to use for silver.

The symbol is the same line in both settings files:

```toml
# signal-pipeline\trading-desk\config.silver.toml and signal-pipeline\signal-service\config.silver.toml
[mt5]
symbol  = "XAGUSD"
```

To start, copy the example to `scripts\pipeline.psd1`, which git ignores, and change the names,
addresses and files in it. Then start the supervisor with `-pipeline`:

```powershell
.\scripts\Start_Pipeline.ps1 -pipeline .\scripts\pipeline.psd1
```

The supervisor checks the definition file before it touches any process. When the file has
mistakes, the supervisor writes all of them to the console and to `supervisor.log` and exits, and
any desk or signal source that was already running stays as it was. Besides mistakes in the form of
the file, the check refuses setups that would send a signal twice or mix the positions of two
desks: two desks with the same settings file or the same port, two signal services with the same
settings file and strategy file, and more than one notification service. Once the check passes, the
`Supervisor started with` line in `supervisor.log` names every process that the supervisor runs,
four with the example file.

The check also compares the strategy names, because a desk acts only on the strategies in its own
strategy file. It refuses a strategy that a signal service runs but that the strategy file of its
desk does not list. Because the desk tells strategy names apart by case, the check compares them
with their case as well. The message names the source, the desk, the strategy and the strategy file
of the desk, such as
`Source main of Desk silver runs strategy MALC that the desk's strategy file does not have: <path>`.
To fix the mistake, add the strategy to the strategy file of the desk, or remove it from the
strategy file of the signal service. A strategy that only the desk lists is not a mistake. The
check reads the strategy names with the Python of the signal service's virtual environment. The
check reports it as a problem when that Python is missing or a strategy file cannot be read. Fix
the problem as below, and then start the supervisor again:

- When the Python is missing, the virtual environment of the signal service has not been set up
  yet. Set it up as [Setting up](#setting-up) describes.
- When the message says that `strategy_names.py` ended with a code, Python could not run the
  script. The supervisor drops what Python writes to the console, so first see the reason: from
  the repository root, run
  `signal-pipeline\signal-service\.venv\Scripts\python.exe -I scripts\strategy_names.py <file>`
  with a strategy file of the definition file. When the reason is the virtual environment, for
  example a base Python that was removed or upgraded, set the environment up again as
  [Setting up](#setting-up) describes. For any other reason, such as a missing
  `scripts\strategy_names.py`, fix what the reason names, for example by restoring the file from
  the repository.
- When a strategy file cannot be read, the file has a mistake, such as a TOML syntax error, which
  the message names. Correct the file.

With a definition file, the `Url` of each desk sets where the desk listens and where its signal
sources send. The supervisor gives these addresses to the desk and the signal service in
environment variables, which take precedence over the settings files, and to the notification
service on its command line. So the addresses in the settings files are not used:

| Without a definition file | With a definition file |
|---|---|
| `server.host` and `server.port` in the desk's settings file | The host and the port of `Url` |
| `desk.url` in the signal service's settings file | `<Url>/order` |
| The `-health_url` parameter of `Start_Pipeline.ps1` | `<Url>/health` |
| `Relay:BackendUrl` of the notification service | `<Url>` |

Other environment variables reach every desk, or every signal service, alike. So a value that all
desks share, such as the account, can still be an environment variable, but a value that differs
from desk to desk belongs in the settings file of each desk. As an environment variable, it would
take precedence over every settings file and give all desks the same value. For the symbol, the
supervisor enforces this: it does not start with a definition file while `MT5_SYMBOL`,
`SIGNAL_MT5_SYMBOL` or `SIGNAL_BYBIT_SYMBOL` is set, and its message names the variable. Of the two
variables below, the first is allowed and the second is refused:

```powershell
$env:MT5_ACCOUNT = "12345678"  # allowed: every desk trades in this account
$env:MT5_SYMBOL  = "XAUUSD"    # refused: every desk would trade XAUUSD
```

The check does not read the settings files, so it does not see whether a desk and its signal
services name the same symbol. Of the strategy files, the check compares only the names, and not the
entry and close directions of each strategy. The directions are compared only by the test that
[The signal pipeline](architecture.md#the-signal-pipeline) in Architecture describes, and only for
the default `strategies.toml` files. The following is also left to the person who writes the files:

- Two desks that trade the same symbol in the same account, through different settings files, use
  different strategy names, so that neither desk closes the positions of the other.
- Two signal services that share a settings file list different strategies, so that no signal is
  sent twice.
- A notification service, at most one in the file, belongs to one desk, so it is used with a source
  app whose notifications are for the symbol of that desk.

`Register_Pipeline_Task.ps1` registers the task under one name, `AlgoTradingPipeline` unless
`-task_name` gives another, and registering again under the same name replaces the task. So with the
default name, there is one task, and it runs what the last registration chose, as the table below
shows:

| Registered with | What the task runs |
|---|---|
| `-pipeline <file>` | Every desk in the definition file, with the signal sources of each desk |
| No `-pipeline` | One desk, with the signal sources in `-sources`, the signal service by default |

```powershell
.\scripts\Register_Pipeline_Task.ps1 -pipeline .\scripts\pipeline.psd1
```

The supervisor reads the definition file each time it starts, so after a change to the file, restart
the whole pipeline: run `Stop_Pipeline.ps1`, and then start the task or run `Start_Pipeline.ps1`.
During the restart, every desk and signal source stops for a moment, so a candle that closes in that
moment gives no signal. Open positions stay in the terminal. If a desk was removed from the file,
check whether the terminal still has open positions that the desk handled.

With a definition file, the log files carry the names from the file:
`trading-desk-gold-<time>.err.log` for the desk `gold`, and
`signal-service-gold-main-<time>.err.log` for its source `main`. `Watch_Logs.ps1`, which
[Checking that it works](#checking-that-it-works) describes, follows the log of one process when it
is given the name of the process with `-name`: the desk name, such as `gold`, for a desk, and the
desk name and the source name joined by a hyphen, such as `gold-main`, for a source. Without
`-name`, it follows the newest log of the chosen kind, which can belong to another desk than the one
meant:

```powershell
.\scripts\Watch_Logs.ps1 desk -name gold
.\scripts\Watch_Logs.ps1 signal -name gold-main
```

The supervisor checks the health of each desk at the `Url` of that desk, and it names the desk in
each alert, such as `Trading desk gold cannot trade`. When one desk stops answering, the supervisor
restarts that desk alone, as the table in [What stops or restarts](#what-stops-or-restarts) shows.

## Checking that it works

The logs are written to the `logs` folder at the repository root, which git ignores. Each time the
desk or a signal source starts, the process writes its standard output and its standard error to a
new pair of files, `.out.log` and `.err.log`, named after the time of that start. Python writes the
logs of the signal service and the desk to standard error, so these logs are in `.err.log`. .NET
writes the log of the notification service to standard output, so this log is in `.out.log`. The
other file of each pair is normally empty. The table below lists the log files:

| File | What it holds |
|---|---|
| `supervisor.log` | Every start, exit and restart of the processes, the health checks that failed, and the `ALERT` lines. A `Skipped the heartbeat check` line means that the supervisor itself was held up, as when the machine slept. After such a pause every heartbeat file looks old, so the supervisor skips that check and restarts no source |
| `signal-service-<time>.err.log` | The signal service's log |
| `trading-desk-<time>.err.log` | The desk's log |
| `notification-service-<time>.out.log` | The notification service's log, when the notification service runs |
| `<process name>.heartbeat` | Nothing. The modified time of the file is the heartbeat of a signal source, such as `signal-service.heartbeat` |

When the supervisor starts, and once a day while it runs, it removes the log files that are older
than 14 days, except those of the running processes. The heartbeat files, one for each signal
source, are not log files, so this cleanup leaves them. When `supervisor.log` has grown past 5 MB,
the next start of the supervisor renames the file with the date and begins a new one. Both limits
are defaults, set by parameters of `Start_Pipeline.ps1`.

To follow a log as it is written, run `Watch_Logs.ps1` with `signal`, `desk`, `notification` or
`supervisor`. The script opens the newest `.err.log` or `.out.log` file of that log, as the table
lists, and shows the lines written from then on, until Ctrl+C. When a process restarts with a new
file, the script switches to the new file within 2 seconds and prints a line that names it. Running
the script in one console window per log shows the whole pipeline at once:

```powershell
.\scripts\Watch_Logs.ps1 signal
.\scripts\Watch_Logs.ps1 desk
```

After a normal start, the desk's log shows `Connected to MetaTrader 5`. The signal service's log
shows one line for each candle length that its strategies use. Each of these lines names the
strategies, the candle length, the symbol and source, and the desk's address. The logs call a candle
a bar. When a strategy needs more candles than the feed has given so far, a line says how many
candles the strategy is waiting for, and the strategy starts once enough candles have closed.

The signal service sends a signal, and logs it, only when one of its strategies returns a direction.
A strategy returns a direction only for a candle that meets its condition for a trade. For example,
MALC, a strategy that compares a fast and a slow moving average, returns a direction for the candle
on which the two averages cross. The signal service's log line gives the signal with its price and
the UTC time of its candle. The desk logs the strategy, direction and price that it received, and
then each position that it opens or closes, on a line of its own. When the desk skips an entry, it
logs a warning with the reason, such as a position already open in the same direction.

The lines below come from a run on a demo account. The signal service ran MALC, one of its
strategies, on one-minute gold candles, and the volume of MALC in the desk's strategy table was
lowered to 0.01. The log lines show the local time of the PC, which was nine hours ahead of UTC in
this run, while the candle times are in UTC. During the run, MALC turned from a buy to a sell:

```text
11-25 15:25:57.840 info  Running MALC on 1m XAUUSD MT5 bars, sending to 127.0.0.1:5000
11-25 15:39:02.606 info  Sent MALC SELL at 3520.89 for the 06:38 UTC bar
```

The desk's log of the same run shows the start of the desk. Later in the log, the sell signal closes
the open buy, and the desk opens a sell of its own:

```text
11-25 15:25:57.972 info  Connected to MetaTrader 5
11-25 15:25:57.983 info  Serving on http://127.0.0.1:5000
11-25 15:39:02.029 info  Received MALC SELL at 3520.89
11-25 15:39:02.314 info  Closed MALC BUY 0.01 at 3520.90
11-25 15:39:02.595 info  Opened MALC SELL 0.01 at 3520.74
```

In these two logs, the candle opened at 06:38 UTC and closed at 06:39 UTC, which is 15:39 in the
local time of the log lines. After a candle closes, the signal service waits for the number of
seconds in its `mt5.grace` setting, 2 by default, because the last price updates of the candle can
reach the terminal late. So the signal left two seconds after the close. The signal service writes
its `Sent` line only after the desk has responded, so the `Sent` line comes after the desk's
`Received`, `Closed` and `Opened` lines.

[Running the service in the signal service README](../signal-pipeline/signal-service/README.md#running-the-service)
shows the same kind of lines from a replay of the synthetic sample, and
[Running the service in the notification service README](../signal-pipeline/notification-service/README.md#running-the-service)
shows the lines of the notification service.

## When something goes wrong

The table below starts from what can be seen and points to where the cause is found:

| What is seen | Where to look |
|---|---|
| An alert says the desk cannot trade | The reason is in the alert. `terminal disconnected` means that the terminal lost its connection to the broker, or that the terminal process ended. For a lost connection, check the network and the connection status of the terminal. When the process ended, a desk with `mt5.path` starts the terminal again when the supervisor next checks the health of the desk, or earlier when a signal arrives. The supervisor logs that the desk is healthy again at the check after that, within about a minute of the alert. When the alert stays, the desk log names the cause on a `Could not connect to MetaTrader 5 again` line, as [When the terminal process ends](../signal-pipeline/trading-desk/README.md#when-the-terminal-process-ends) describes. A desk without `mt5.path` connects again only after the pipeline is restarted. `not logged in` means that the terminal gives no account information, usually because it is not signed in to any account, and `signed in to another account` means that the terminal is signed in to an account other than the one in the desk's settings. In both cases the desk turns down each signal of its strategies with `500` until the terminal is signed in to that account. The signal sources do not send a turned-down signal again, so sign in to that account in the terminal, then check the open positions of the desk's strategies: a close signal that was turned down has left its positions open. `algo trading disabled` means the Algo Trading button in the terminal's toolbar is off, and turning the button on is enough. The supervisor logs when the desk is healthy again |
| An alert says the desk is not answering | The supervisor has already stopped the hung desk and started it again, so this alert needs no action for the desk to run. The desk's previous `.err.log`, from before the restart, may show why the desk hung |
| A notification says that the pipeline did not start | The `Supervisor could not start` line in `supervisor.log` gives the whole reason. When the check of a definition file lists problems, the notification names only the file, and the problems follow on the next lines of the log. Correct what the reason names, and then start the task or `Start_Pipeline.ps1` again. When the build of the notification service failed, run the `dotnet build` command that the reason names to see the compiler errors |
| An alert says a signal source is stuck | The supervisor has already restarted the source, and when the source runs again, a notification says so and no action is needed. The source's log from before the restart shows the last work of the source. When that work was a call to the terminal, check that the terminal responds. When the restarts repeat, see the next row |
| `supervisor.log` repeats `<process name> has not moved its heartbeat file for <seconds> s` at each restart | The source gets stuck again after each restart, and the alert is not shown again. `Could not write the heartbeat file` in the source's log means that the source cannot write to the `logs` folder, so check the rights on the folder and the free disk space. Otherwise, one of four setups keeps the file from being updated within `-stall_seconds`, 180 seconds by default. When a strategy works on one candle for longer than `-stall_seconds`, start the supervisor with a higher `-stall_seconds`, or register the scheduled task again with it. When the `Relay:PollInterval` of the notification service is longer than `-stall_seconds`, shorten the interval. When the arguments of a source give `--heartbeat` or `--Relay:HeartbeatPath`, in `Arguments` of the definition file or in `-notification_arguments`, remove the argument. When a replay of a long file runs at `speed = 0`, run the replay outside the supervisor, or give the replay a `speed` above 0 |
| The desk keeps restarting | The desk's `.err.log`. A failed connection to the terminal or sign-in, shown as `initialize` or `login` in the log, usually means the terminal is not running or not signed in, or the account or server in the configuration is wrong. `Symbol <name> not found` means the terminal does not know the symbol in the desk's `mt5.symbol`, so correct the setting to the name that the broker uses. When another program already listens on the port of the desk, the desk exits right after it starts, so give the desk another port |
| The signal service keeps restarting | The signal service's `.err.log`. A mistake in `config.toml` or `strategies.toml` stops the start with a message that names the file and the mistake. With the `mt5` feed, `<name> is not known to the terminal` means the terminal does not know the symbol in the signal service's `mt5.symbol`, so correct the setting to the name that the broker uses. `<name> is not shown in Market Watch of the terminal` means the symbol is hidden from the terminal's Market Watch, so show the symbol in Market Watch |
| The signal service warns `Could not reach the terminal` | Start the terminal, or correct the path in the signal service's `mt5.path`. Until it reaches the terminal, the service keeps trying, with a wait that grows each time up to a minute, and it carries on by itself once the terminal is there |
| The signal service warns `Desk not reachable` or `Desk answered` | `Desk not reachable` means nothing was listening at `desk.url`. Check that the desk is running and that `desk.url` gives the desk's address and port. `Desk answered` gives the error code that the desk returned, and the desk's log gives the reason. In both cases, the signal is not sent again |
| The signal service logs `Skipped` for an old candle | The feed lost its market data source for a while and caught up afterwards. Signals from candles that closed more than one candle length ago are dropped on purpose, so no action is needed |
| The signal service warns that the PC clock is off | The PC clock differs from the broker's server by more than two seconds, a limit apart from `mt5.grace`. The feed uses the PC clock to tell when the newest candle has closed, so a clock that is off makes the feed read the candle too early or too late. Check the Windows time sync |
| The signal service warns that a candle took long | The strategies that use the same candle length took, together, more than a tenth of that candle length. [Running the service in the signal service README](../signal-pipeline/signal-service/README.md#running-the-service) describes how the strategies can be split between services. Without a definition file, the supervisor runs one signal service. With a definition file, a desk can have more than one signal service, each with its own strategy file, as [Running more than one desk](#running-more-than-one-desk) describes |
| Signals came while the desk was down | Signals that arrive while the desk is down are not sent again later. A missed entry or a missed change of direction can therefore leave the positions in MetaTrader 5 different from the strategy's last signal until its next signal |
| A signal is received but no order is placed | The desk logs a warning with the reason. `Unknown strategy` means that the desk's `strategies.toml` does not have the strategy, and `Strategy <name> ignores <direction>` means that the strategy's table in that file lists the direction neither in `sides`, its entry directions, nor in `closes`, its close directions. `Skipped` means that the desk did not open the position, because a position in the same direction is already open, the signal has no price, or the price is further from the broker's current price than `trading.max_price_deviation` allows |
| The notification service is chosen but sends nothing | Look first at the notification service's log. The notification service sends signals only when its source app is named in `Relay:SourcePackage` and Windows allows the notification service to read notifications. [Setting up in the notification service README](../signal-pipeline/notification-service/README.md#setting-up) explains both |

After a restart, no old signal is sent. The signal service uses the candles that it reads at the
start only as history for its strategies, and it gives signals only for candles that close after the
start. The notification service sends only notifications that are at most 5 seconds old by default,
and it ignores older ones. So a notification that arrived while the notification service was down is
left out rather than sent late, at a price that may no longer hold.
