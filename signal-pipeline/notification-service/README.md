# Notification service

The notification service turns Windows notifications into signals for the trading desk. It reads the
notifications of one desktop app, called the source app here, on the same machine. When a
notification carries a signal, the service posts the signal to the desk's `POST /order` endpoint.
Each signal names a strategy, a direction and, for an entry, a price.
[How a signal is handled](../trading-desk/README.md#how-a-signal-is-handled) in the trading desk
README lists every direction.

Some desktop apps report an event only by showing a Windows notification. The service lets such an
app send signals to the desk without the app connecting to the desk, and without a port opened on
the machine, as [No inbound endpoint](../../docs/security-design.md#no-inbound-endpoint) in the
security design explains. The service only decides which notifications carry a signal. The desk
decides whether a signal becomes an order, and sets the volume, the take profit and the stop loss.
The service is optional, because signals normally come from the
[signal service](../signal-service/README.md). The supervisor script
[`Start_Pipeline.ps1`](../../scripts/Start_Pipeline.ps1) starts the notification service only when
its `-sources` parameter names it. The service is written in C# on .NET 10. In the code and in the
log, a notification is also called a toast or an alert.

## How a notification becomes a signal

The service checks for a new notification ten times a second by default. Each check reads the
newest notification that Windows keeps for the signed-in user, and takes four steps:

1. **Read.** The service reads the package family name of the app that showed the notification,
   which identifies the app, and the notification's id, its creation time and its lines of text.
   The first line is the title, and the lines after it form the body.
2. **Filter.** The service goes on only when the notification comes from the source app and is
   newer than the last notification that passed this step. The notification must also be at most
   five seconds old by default, so that the service does not send a signal that is no longer
   current.
3. **Parse.** The service reads the body as a JSON signal. The signal must name a strategy and a
   direction. The key names may be in any letter case, and the price may be written as a number
   or as text. When the body is not a signal, the service logs the body on one line and takes no
   further step.
4. **Send.** The service posts the signal to the desk. A signal without a price is sent without
   the `Price` key. When the desk returns a success status, the service logs the strategy, the
   direction, the price when the signal has one, and the time from the creation of the
   notification to the desk's response.

In the code, each step is one class. The diagram below shows the classes in the order of the
steps:

```mermaid
flowchart LR
    APP["Source app"] -- "Windows notification" --> READ["ToastReader"]
    READ --> FILTER["ToastFilter"]
    FILTER --> PARSE["SignalParser"]
    PARSE --> SEND["OrderClient"]
    SEND -- "POST /order" --> DESK["Trading desk"]
```

The service logs one warning line for a signal that the desk does not accept, and does not send
the signal again. This happens when nothing listens at the desk's address, when the desk returns an
HTTP error status, and when the desk does not respond within the `Timeout` setting, five seconds by
default. A signal sent later could be filled at a price that no longer holds, so the
service leaves the signal out rather than sending it late. When any other error stops a check, the
service logs the error with its stack trace. After a warning or an error, the next check runs as
usual.

## Setting up

The source app must be a packaged app, because the service recognizes the source app by its
package family name. PowerShell lists the installed packages with their names:

```powershell
Get-AppxPackage | Select-Object Name, PackageFamilyName
```

The value in the `PackageFamilyName` column goes into the `Relay:SourcePackage` setting, described
under [Settings](#settings). The setting has no default, and the service does not start until the
setting is set. Without it, the service stops at the start with this message:

```text
11-29 12:53:34.909 fail  Hosting failed to start
Microsoft.Extensions.Options.OptionsValidationException: Relay:SourcePackage is not set; set it to the package family name of the app whose notifications carry the signals
```

The body of a notification must be a signal in the JSON format that the desk's `/order` endpoint
accepts:

```json
{"Strategy": "MALC", "Direction": "BUY", "Price": 2000.5}
```

The service also reads the key names in any letter case and the price written as text, as the Parse
step above describes. A signal without a price is sent as well. The desk then skips an entry,
because the desk compares the price of each entry with the broker's current price. A close needs no
price. The file [`contract/signals.json`](../contract/signals.json) holds example notifications,
each with the request that the service sends for it, or with no request when the notification is not
a signal.

Windows lets the service read notifications only after the user allows notification access, under
Settings > Privacy & security > Notifications. Without that access, the service logs a warning
when it starts and cannot read the notifications. Whether Windows shows a banner for a
notification is a separate setting. The service reads the notifications that Windows keeps in the
notification centre, so a signal reaches the desk even when no banner appears.

The service keeps out the notifications of other installed apps by their package family name, as
[The notification service](../../docs/security-design.md#the-notification-service) in the security
design describes. Like the desk, the service trusts the programs of the signed-in user, so the
pipeline is meant for a machine that only the person who runs it signs in to, as
[Assumptions](../../docs/security-design.md#assumptions) in the security design describes. A signal
that the service sends becomes an order only if it passes the desk's checks of the strategy, the
direction and the price. The terms of the source app decide whether its notifications may be used
for automated trading.

## Settings

The service reads its settings from the `Relay` section of
[`src/NotificationService/appsettings.json`](src/NotificationService/appsettings.json), from
environment variables and from command-line arguments. Environment variables take precedence over
the file, and command-line arguments take precedence over both. For `SourcePackage`, the
environment variable is `Relay__SourcePackage`, and the argument is
`--Relay:SourcePackage=Example.SignalApp_0000000000000`. The supervisor passes such arguments to the
service through its `-notification_arguments` parameter.

The table below lists every setting in the `Relay` section:

| Setting | Default | Meaning |
|---|---|---|
| `SourcePackage` | none, required | The package family name of the source app |
| `BackendUrl` | `http://127.0.0.1:5000` | The address of the trading desk, without `/order` |
| `PollInterval` | `00:00:00.100` | The time from the start of one check to the start of the next |
| `FreshnessWindow` | `00:00:05` | The greatest age at which a notification is still handled |
| `Timeout` | `00:00:05` | How long the service waits for the desk's response before it gives the signal up |
| `HeartbeatPath` | none | A file whose modified time the service updates after a read of the notifications, at most once in 10 seconds. The supervisor sets it and restarts the service when the file stops changing, as [Heartbeat files](../../docs/operations.md#heartbeat-files) in Operations describes |

The service checks the settings when it starts, so a mistake stops the service before any
notification is read. `SourcePackage` must be set, `BackendUrl` must be an absolute address, and
`PollInterval`, `FreshnessWindow` and `Timeout` must be above zero. The message names each setting
that is wrong, such as `Relay:Timeout must be above zero`, and lists all of them at once. The
message for a missing `SourcePackage` is shown under [Setting up](#setting-up). The `Logging`
section of the same file sets which log lines are shown.

## Running the service

The service runs on Windows 10 or 11 and is built with the .NET 10 SDK. To build the service and
start it, run these commands from this folder, with the package family name of the source app in
place of the example:

```powershell
dotnet build NotificationService.slnx --configuration Release
dotnet run --project src/NotificationService --configuration Release -- --Relay:SourcePackage=Example.SignalApp_0000000000000
```

In daily use, `Start_Pipeline.ps1` builds the service when the service's program file is missing,
and starts the service again when the service stops, as
[Starting and stopping](../../docs/operations.md#starting-and-stopping) in Operations describes. The
service writes its log to the console. Under the supervisor, the log goes to a file in the `logs`
folder at the repository root, as
[Checking that it works](../../docs/operations.md#checking-that-it-works) in Operations describes.

Each log line starts with the date and time of the PC and a four-letter level, such as `info` or
`warn`. The lines below came from a run with Windows Terminal set as the source app, in which a
test script showed notifications as Windows Terminal. A small local server on port 5055 accepted the
signals in place of the desk, and was stopped before the last notification:

```text
11-29 12:53:14.807 info  Relaying Microsoft.WindowsTerminal_8wekyb3d8bbwe signals to 127.0.0.1:5055
11-29 12:53:17.672 info  Ignored a non-signal alert: "Build finished"
11-29 12:53:19.710 info  Sent MALC BUY at 2000.5, 0.12 s after the alert
11-29 12:53:21.651 info  Sent MALC CLOSE_BUY, 0.05 s after the alert
11-29 12:53:26.824 warn  Could not send MALC SELL to the desk: No connection could be made because the target machine actively refused it.
```

## Limits

Each of the limits below follows from how the service reads notifications:

- Only a packaged app can be the source app, because an app without a package has no package family
  name.
- Each check reads only the newest notification. When two notifications arrive between two checks,
  only the newer one goes through the four steps, and the older one is never handled.
- The service handles one notification at a time. While the service waits for the desk's response,
  for at most `Timeout`, it reads no new notification. A notification that arrives during that wait
  is handled at the next check, but only when it is still the newest and at most `FreshnessWindow`
  old.
- The service keeps no record between runs. When the service starts, it handles the newest
  notification if that notification is at most `FreshnessWindow` old, even when the run before had
  sent it. With the default settings, the supervisor waits five seconds before it starts a stopped
  service again, so by then the notifications from before the stop are too old to be handled. A
  `FreshnessWindow` longer than that wait can let a restarted service send a signal again.
- Windows keeps the notifications of each signed-in user apart, so the service runs in the session
  of that user and not as a Windows service.
  [`Register_Pipeline_Task.ps1`](../../scripts/Register_Pipeline_Task.ps1) registers a task that
  starts the supervisor when the user signs in. The task passes the script's own `-sources`
  parameter on to the supervisor, so the notification service runs from that task only when
  `-sources` names it.

## Tests

The tests read no Windows notifications and send no request to a desk. To run the tests, run this
command from this folder:

```powershell
dotnet test NotificationService.slnx
```

The tests use test doubles in place of Windows, the desk and the clock. The service reads
notifications through the `IToastSource` interface, and the tests give the service a fake source
that returns planned notifications. The service takes its clock as a `TimeProvider`, so the tests
can set the time. The service posts the signals through an `HttpClient` that it is given, and in
the tests that client records each request instead of sending it. The tests cover every class
except `ToastReader`, the class that reads the notifications from Windows.

Each test class covers one part of the service:

- **SignalRelayWorkerTests** check that a fresh signal reaches the desk and is logged with the time
  since the notification was created, with or without a price. They check that a notification from
  another app is left alone, and that a notification that is not a signal is logged on one line.
  They check that a desk which cannot be reached, returns an error status or does not respond is
  reported as a warning, and that a failed read does not stop the service. They also check the line
  that names the source app and the desk at the start, and the warning when notification access is
  not allowed.
- **RelayServicesTests** build the service in the same way as the program, with the test doubles in
  place. They check that the message names each setting that is missing or out of range, and that
  all of them are reported at once. They also check that a signal reaches the desk at the configured
  address, and that a desk which does not respond within `Timeout` is reported as a warning.
- **RelayOptionsTests** check that no source app is set by default, that the settings are valid once
  the source app is set, and that `Timeout` is five seconds by default.
- **ToastFilterTests** check the source app, a notification seen twice, a notification that is older
  than the last one that passed, and the edge of the age limit. They also check that a notification
  from another app does not block a later notification with the same id.
- **SignalParserTests** check key names in any case, the price as a number or as text, and bodies
  that are not signals.
- **OrderClientTests** check the endpoint, the JSON body with and without a price, and the error
  when the desk returns an error status.
- **CompactConsoleFormatterTests** check the log format: the time, the level name and the message on
  one line, and an exception written on the lines below.
- **ContractTests** read the example notifications in
  [`contract/signals.json`](../contract/signals.json), a file that the tests of the signal service
  and of the desk also read. They check that each notification becomes the request in the file, or
  is rejected when the file gives no request.

The code follows the Microsoft C# conventions, with the settings in
[`.editorconfig`](.editorconfig). CI runs `dotnet format --verify-no-changes` on a Windows runner,
before the build and the tests, and fails on a file that does not follow the conventions.
[Testing and CI](../../docs/testing.md) describes how to run all the checks of the repository, how
to fix a check that fails, and what CI runs.
