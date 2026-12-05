# Security design

English | [한국어](security-design.ko.md)

This document explains how the system keeps other people from placing orders through it, and how it
keeps the account details on the machine. Both goals matter because the system can place real orders
on a trading account. The sections below cover the assumptions that the design rests on, the checks
that each part makes on what it receives, and the risks that remain within the assumptions.
[Architecture](architecture.md) describes the parts that the sections name.

## Assumptions

The checks in this document protect the orders and the account details only on the setup that the
four assumptions below describe, and a setup outside them is outside the scope of this design. The
design also has a condition on the machine: only the operator, the person who sets up and runs the
system, signs in to it, and a sign-in password and regular Windows updates protect it. The system
needs this condition because it trusts the programs of the signed-in user (assumption 3). The four
assumptions are these:

1. The whole system runs on one personal Windows machine, in the session of the user who is signed
   in and with that user's rights. [How it runs and is supervised](#how-it-runs-and-is-supervised)
   describes how the programs of the system are started in that session.
2. The trading desk, the program that turns signals into orders, receives requests only on a
   loopback address, which only programs on the same machine can reach. The desk is meant for
   signals from programs on the same machine, so it uses a loopback address instead of
   authentication and TLS, and a desk that other machines can reach is outside this design.
   [No port open to the outside](#no-port-open-to-the-outside) describes the address and how it is
   checked.
3. The system trusts the programs of the signed-in user, because such a program can already trade
   through the signed-in MetaTrader 5 terminal without the system. So the desk acts on a request
   from any program that can reach its loopback address, and the optional notification service,
   which turns Windows notifications into signals, reads the notifications in the signed-in user's
   session. [Remaining risks](#remaining-risks) describes the points that the operator watches
   because of this trust.
4. The MetaTrader 5 terminal keeps the connection to the broker and the password of the trading
   account. The desk signs in through the terminal with only the account number and the server
   name, as [MetaTrader 5](#metatrader-5) under What each step checks describes.

## No port open to the outside

With the default settings, no part of the system accepts connections from outside the machine. The
trading desk is the only part that receives requests. Its default address is `127.0.0.1`, which only
programs on the same machine can reach. Every connection between the machine and the outside is
started from the machine.

Two kinds of connection leave the machine while the system runs. The MetaTrader 5 terminal connects
to the broker. The signal service, the program that computes signals from market data, reads candles
through a feed, which is the part of the service that reads one market data source. Some feeds
connect to a public source:

| From | To | When | What it carries |
|---|---|---|---|
| MetaTrader 5 terminal | The broker's trade server | While the terminal runs | Prices, orders and account data, which the terminal itself sends and receives |
| Signal service | A public market data source, such as Bybit (`api.bybit.com` over HTTPS and `stream.bybit.com` over WebSocket) | Only when the signal service uses a feed for that source | Public candles, requested without an account or a key |

A feed for another market data source would add a connection like the one to Bybit: the signal
service starts that connection, and no port is opened.
[Market data sources](../signal-pipeline/signal-service/README.md#market-data-sources) in the signal
service README explains how such a feed is added.

By default, the parts inside the machine reach each other over the loopback address. The signal
service and the notification service, the two programs that send signals to the desk and are called
the signal sources, post their signals to the desk's `/order` endpoint there. The supervisor, the
PowerShell script that starts and watches the other programs, checks the desk's `/health` endpoint
over the loopback address too. The signal service sends its requests straight to the desk, without
any proxy that is set up on the machine. The desk, the signal service and the analytics notebook,
which reads the trade history for review, reach the MetaTrader 5 terminal through the `MetaTrader5`
Python package, which connects to a terminal on the same machine.

The desk's address can be changed in three places: `server.host` and `server.port` in the desk's
settings file, the environment variables `TRADING_DESK_HOST` and `TRADING_DESK_PORT`, and the `Url`
of the desk in a definition file, the file that lists the desks for the supervisor to run. When the
supervisor runs from a definition file, it checks the host in the `Url` of each desk. It
accepts `localhost`, `::1`, and the addresses in `127.0.0.0/8` except `127.0.0.0` and
`127.255.255.255`, two addresses that the desk cannot listen on. The supervisor refuses every other
host, and it also refuses a loopback address written in the mapped IPv6 form, such as
`[::ffff:127.0.0.1]`. When it refuses a `Url`, the supervisor starts no desk and no signal source,
and reports the problem in a Windows notification and in `supervisor.log`, as
[Running more than one desk](operations.md#running-more-than-one-desk) describes. Without a
definition file, the supervisor does not check the host. The desk then reads its host from its
settings file or from `TRADING_DESK_HOST`. With or without a definition file, the desk writes the
address that it listens on to its log when it starts, on a line such as
`Serving on http://127.0.0.1:5000`.

## No inbound endpoint

Signals from outside the machine are not accepted, because an endpoint that received them would need
an address that can be reached from the internet. That address would need authentication, TLS,
protection against repeated or forged requests, regular updates and monitoring. Because the system
can place real orders, it opens no such endpoint and takes every signal from inside the machine.

Signals from another program on the machine can come through the optional notification service
instead. The [Notification service](../signal-pipeline/notification-service/README.md) reads the
Windows notifications on the machine and posts the ones that carry a signal to the desk, so nothing
waits for connections from outside. The notification service is needed only for such signals: in the
default setup, the signal service posts its signals straight to the desk, without notifications.

## What each step checks

Each part checks what it receives before it passes it on, so that a mistaken or unexpected message
does not become an order. These checks matter even with no access from outside, because a message
from a program on the machine can still be late, repeated or wrong. The subsections below describe
the checks of each part, which in short are these:

- The signal service runs only the strategy code in the repository and sends no late signal.
- The notification service passes on only new notifications that carry a signal, from one app that
  the operator names.
- The desk acts only on the strategies and directions in its settings, limits the size of the
  positions that one strategy holds, and skips an entry whose price is far from the broker's price.
- The desk sends no order unless the MetaTrader 5 terminal is signed in to the account in the desk's
  settings, and no code of this repository handles the password.

### The signal service

The signal service runs only the strategy code that is registered in the repository. A strategy
is a named set of rules that decides when to trade, and the code of each kind of strategy is a class
registered in `STRATEGIES` in `signal_service/strategies/__init__.py`. The service's strategy file,
`strategies.toml`, has a table of settings for each strategy, and the table picks one of these
classes by a `kind` name. The strategy file has no place for a module path, so a change to it cannot
make the service run other code.

The signal service also sends no late signal. The candle length is the period that one candle
covers, such as one hour. When the candle that a signal comes from closed more than one candle
length ago, for example more than an hour ago for one-hour candles, the service does not send the
signal to the desk and writes a `Skipped` line to its log instead. So after a lost connection, the
candles that a feed delivers late do not turn into orders.

### The notification service

The notification service reads notifications only after the operator allows notification access
for it in the Windows privacy settings. It logs a warning when it starts without that access. The
access covers the notifications of every app, so the service reads each new notification whatever
app shows it, and keeps only those of one app, the source app, whose notifications carry signals.
The operator names the source app in the `Relay:SourcePackage` setting of the service by its package
family name, the name under which Windows knows an installed app package. The setting can be given
in the service's `appsettings.json`, in an environment variable or on the command line, as
[Setting up](../signal-pipeline/notification-service/README.md#setting-up) in the service's README
describes. The service does not start until the setting names an app, and once it runs, it discards
the notifications of every other app without logging them. The supervisor runs the notification
service only when the supervisor's `-sources` parameter, which chooses the signal sources, or a
definition file includes it. In a setup that does not include it, no program of this repository
reads notifications.

Of the notifications from the source app, the service handles only those that were created within
the last 5 seconds by default (`Relay:FreshnessWindow`) and after the last notification that it
handled. It sends a handled notification to the desk when its text is in the signal format that the
[How a notification becomes a signal](../signal-pipeline/notification-service/README.md#how-a-notification-becomes-a-signal)
in the notification service README describes, and otherwise writes the text to the service's log.
Because of this time limit, a restart of the service does not send the older notifications that are
still in the notification center.

The notification service takes signals only from the notifications that Windows reports as coming
from the source app, so the notifications of other apps are kept out. Another app cannot pass for
the source app with its own notifications, because Windows reports an app by its package family
name, not by the name shown on screen. The last part of a package family name is a hash of the
publisher in the package's signing certificate, so a package from another publisher cannot have the
same package family name. Like the desk, the service trusts the programs of the signed-in user
(assumption 3), and a signal that it sends still goes through the checks of the desk below.

### The trading desk

The desk checks each message before it places an order. A message is the request that a
signal source posts to the desk's `/order` endpoint. Each message names a strategy, a direction and
a price. `BUY` and `SELL` are the entry directions, which open positions on the buy side or the sell
side, and the other directions, such as `CLOSE_BUY`, close positions.
[How a signal is handled](../signal-pipeline/trading-desk/README.md#how-a-signal-is-handled) in the
desk's README lists all the directions. Each strategy has a table of settings in the desk's own
`strategies.toml`, a file separate from the signal service's `strategies.toml`. The desk makes these
checks:

- The desk returns `400` for a request without a strategy or a direction.
- It logs a warning and ignores the message when the strategy is not in its `strategies.toml`, or
  when the strategy's table does not list the direction.
- It skips an entry when the strategy already holds a position on the same side.
- It compares the price in the signal with the broker's current price, and skips the entry when the
  two differ by more than `trading.max_price_deviation`, 0.01 percent by default. It also skips the
  entry when the price is missing, is not a finite number, or is not above zero.

A message cannot set the size of an order, so one wrong message is limited in what it can open. The
volume of each position (`volume`), the take profits (`take_profits`) and the stop loss come from
the strategy's table, and an entry opens one position for each value in `take_profits`. Because the
desk skips an entry while the strategy holds a position on that side, the volumes of the positions
that a strategy holds on one side add up to at most `volume` times the number of values in
`take_profits`.

A wrong message can still close open positions, but only those of the strategy that the message
names. A closing message closes them. An entry can close them too when the strategy's table lists
both `BUY` and `SELL`, because an entry of such a strategy first closes the strategy's positions on
the other side.

The price check keeps a late, repeated or mistaken entry from being filled at a price far from the
price in the signal. Closing messages are not price-checked, because a close only takes positions
off and never opens one.

### MetaTrader 5

The MetaTrader 5 terminal keeps the password. The desk signs in with only the account number and the
server name when it starts, and the terminal uses the password that it has stored. The signal
service only reads candles, so it uses the terminal as it is signed in and needs no account details.
No code in this repository reads, writes or passes a password.

The desk sends no order unless it can confirm that the terminal is signed in to the account in the
desk's settings. It checks the account at every health check, before it reads the positions for an
entry or a closing message, and before each order. The check fails in two cases: the terminal is
signed in to another account, for example after someone switched accounts in the terminal, or the
terminal answers but gives no account information, for example because it is not signed in to any
account.

While the check fails, the desk returns `500` for each entry or closing message of a strategy in its
table. Its health check reports `signed in to another account` or `not logged in`, so the supervisor
shows an alert, and [When something goes wrong](operations.md#when-something-goes-wrong) in
Operations gives what to do for each alert. When someone signs the terminal in to the account in the
desk's settings again, the desk trades again from the next signal. When the desk's settings give the
terminal's path in `mt5.path` and that terminal is restarted, the desk itself signs the restarted
terminal in to that account. If the terminal is not on that account after this sign-in, the desk
logs `the terminal is not signed in to the account` and tries again every 30 seconds.

## Configuration and secrets

The account number and the server name are not passwords, so nobody can sign in to the account with
the two alone. They still tell which account the system trades, so the system keeps them on the
machine, out of the code and out of git, in the ways below. The last of them also keeps any other
secret out of git:

- The desk reads them from the environment variables `MT5_ACCOUNT` and `MT5_SERVER`, or from its
  `config.toml`, which git ignores. Only
  [`config.example.toml`](../signal-pipeline/trading-desk/config.example.toml), with placeholder
  values, is committed.
- The desk's log and its responses to `/order` and `/health` never show the account number or the
  server name, and tests check this.
- The analytics notebook does not sign in. It reads the account that is signed in to the running
  terminal, so no account details are written in the notebook, and the committed notebook holds no
  outputs.
- [gitleaks](https://github.com/gitleaks/gitleaks) scans the whole git history for keys, passwords
  and tokens. It runs in CI on every push to `main` and every pull request, and locally in
  `Test_Pipeline.ps1`. A finding fails the `Secret scan (gitleaks)` job in CI and the `repository`
  check of `Test_Pipeline.ps1`.

## Local data

The system writes the files in the table below on the machine, and none of them holds a password or
account details. Git ignores the ones inside the repository folder. The table gives where each file
is kept and what it holds:

| File | Where | What it holds |
|---|---|---|
| Databases of the simulator, the MQL5 tool that tests grid strategies on stored candles | SQLite files in the terminal's `MQL5\Files` folder | Candles and the results of simulated runs |
| Logs of the desk and the signal sources, such as `trading-desk-<time>.err.log` | The folder that the `-log_dir` parameter of the supervisor names, `logs` in the repository by default | What each program reports while it runs |
| `supervisor.log` | The same folder as the logs | The starts, exits and alerts of the processes that the supervisor runs |
| Heartbeat files, `<process name>.heartbeat`, one for each signal source | The same folder as the logs | Nothing. The time that the file was last changed shows that the source is still running |
| `supervisor-<process ID>.pid` | `logs` in the repository, even when `-log_dir` names another folder | Nothing. It marks that the supervisor is running |

The desk's log keeps the strategy, direction and price of each message that the desk receives. The
notification service's log keeps the text of each notification that comes from the source app but is
not in the signal format. So before sharing the log folder, check these two logs for text that
should stay private.

## How it runs and is supervised

The supervisor, `Start_Pipeline.ps1`, starts the desk and the signal sources in the session of the
signed-in user, and a scheduled task can start the supervisor when that user signs in, as
[Starting at sign-in](operations.md#starting-at-sign-in) in Operations describes. The scheduled task
runs with the user's normal rights, not as an administrator, so that the supervisor and the
processes that the supervisor starts can do no more than the signed-in user can. The system also
does not run as a Windows service, because the notification service can read notifications only in
the session of the user who receives them.

With a definition file, the supervisor checks the file before it touches any process. When the file
has one of the setups below, the supervisor reports the problem in a Windows notification and in
`supervisor.log` and ends there, so the processes that are already running keep running and no new
process starts:

- two desks with the same settings file, which would trade the same symbol, the instrument that a
  desk trades, in the same account and act on each other's positions
- two signal services with the same settings file and strategy file, which would send each signal
  twice
- more than one notification service, which would also send each signal twice
- `MT5_SYMBOL`, `SIGNAL_MT5_SYMBOL` or `SIGNAL_BYBIT_SYMBOL` set in the supervisor's environment,
  which every desk or every signal service would read, so that all of them would get the same
  symbol
- a `Url` with a host that the check in
  [No port open to the outside](#no-port-open-to-the-outside) refuses

When the checks pass, or when the supervisor runs without a definition file, it first stops every
desk and signal source of this repository that is still running, such as one left from an earlier
supervisor, and then starts its own. So a signal source from an earlier run cannot run beside the
new one and send each signal a second time.

While the processes run, the supervisor raises an alert in four cases: (1) a desk reports that it
cannot trade, for example because the terminal is signed in to another account, (2) a desk stops
answering, (3) a signal source stops updating its heartbeat file, and (4) a process keeps
restarting. Each alert is a
Windows notification together with an `ALERT` line in `supervisor.log`, and neither leaves the
machine. [When something goes wrong](operations.md#when-something-goes-wrong) gives what to check
for each alert.

## Remaining risks

The checks above keep a late, repeated or mistaken signal from becoming an unintended order. Two
points still deserve the operator's attention, because the system trusts the programs of the
signed-in user (assumption 3). Keeping the machine to the operator, as [Assumptions](#assumptions)
describes, keeps both points in the operator's hands, and the logs let the operator check them:

- The desk acts on a message to its `/order` endpoint that passes its checks, whichever program on
  the machine sent it. The desk's log shows every message that the desk received, with its strategy,
  direction and price, and each signal source logs every signal that it sends. Comparing the logs
  shows a message that came from a program other than the signal sources.
- A program on the machine can trade through the signed-in terminal without the desk, as it can when
  MetaTrader 5 is used without this system. The desk logs every position that it opens or closes on
  an `Opened` or `Closed` line, so comparing the terminal's trade history with the desk's log shows
  a trade that was made outside the desk.

When the logs show a message or a trade that the operator does not recognize, `Stop_Pipeline.ps1`
stops the supervisor, the desks and the signal sources, as [Stopping](operations.md#stopping) in
Operations describes.

MetaTrader and MQL5 are registered trademarks of MetaQuotes Ltd. Bybit is a trademark of its owner.
This project is not affiliated with or endorsed by either company.
