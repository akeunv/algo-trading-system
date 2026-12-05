# Trading desk

The trading desk turns signals into orders in MetaTrader 5. Each signal names a strategy, a
direction and a price. The desk checks the signal and then opens or closes positions, with the
volume, take profit and stop loss from the strategy's table in its own `strategies.toml`. The
desk does not decide when to trade: the program that sends the signal decides. The desk is the
only part of the signal pipeline that places orders.

The programs that send signals to the desk are called signal sources here. They are the
[signal service](../signal-service/README.md) and the optional
[notification service](../notification-service/README.md). The desk is a small Flask
application, and it places orders through the `MetaTrader5` Python package. It runs on
[waitress](https://docs.pylonsproject.org/projects/waitress/), a production WSGI server, rather
than on Flask's built-in development server.

The desk listens on `127.0.0.1` by default, so only programs on the same machine can reach it. The
desk has no authentication of its own. It trusts every program that can reach its address, which by
default means every program on the same machine, as the [security
design](../../docs/security-design.md#no-port-open-to-the-outside) note explains.

## How a signal is handled

Every signal source sends each signal to `POST /order` as JSON in the same form:

```json
{"Strategy": "MALC", "Direction": "BUY", "Price": 2345.67}
```

The price can be a number or text that reads as a number, such as `"2345.67"`.

The desk first checks the strategy and the direction of each request:

- The desk returns `400` for a request without a strategy or a direction, and for a body that is
  not JSON.
- A strategy that is not in [`strategies.toml`](strategies.toml), and a direction that the
  strategy's table does not list, are logged as warnings and ignored.

The desk handles the other requests by their direction. `BUY` and `SELL` are entries, and `CLOSE`,
`CLOSE_BUY`, `CLOSE_SELL` and `PARTIAL_BUY` are closes.

**An entry** opens new positions. The desk takes three steps before it opens anything:

1. If the strategy already holds a position on the same side, the desk skips the signal and logs
   the reason.
2. The desk compares the price in the signal with the broker's current price: the ask for a buy and
   the bid for a sell. If the two are further apart than `max_price_deviation` percent of the
   broker's price, the desk skips the signal and logs the reason. A price that is missing, is not a
   number or is not above zero is skipped in the same way. This price check keeps a late or mistaken
   signal from being filled at a very different price.
3. If the `sides` key of the strategy's table lists both `BUY` and `SELL`, the desk first closes
   the strategy's positions on the other side: its sell positions before a buy, and its buy
   positions before a sell.

The desk then opens one position for each take profit in the strategy's table. Each of these
positions has the volume and the stop loss from the table. The take profit and the stop loss are
both set as a percentage away from the current price, which is the ask for a buy and the bid for a
sell. Each order carries the strategy name as its MetaTrader 5 comment, and the desk finds the
positions of a strategy by this comment.

The desk keeps no record of the positions itself. For each signal, it reads the strategy's open
positions from MetaTrader 5, so a restart of the desk loses nothing. The desk also handles one
`/order` request at a time. When two entries on the same side for the same strategy arrive together,
the second one therefore finds the position that the first one opened, and is skipped.

Every order is for the one symbol in the desk's settings, `mt5.symbol`, because a signal does not
name a symbol. [Setting up](../../docs/operations.md#setting-up) in Operations explains how this
symbol relates to the symbol of the signal service. The terminal sends no prices for a symbol that
is hidden from its Market Watch. When the desk starts, it therefore adds the symbol to Market Watch
if the symbol is not shown there. The desk checks again before every order, in case the symbol was
hidden after the start. If the terminal has no symbol with the name in `mt5.symbol`, for example
because the broker does not offer it or the name is misspelt, the desk stops at the start with the
message `Symbol <name> not found`.

**A close** only takes positions off, so the desk carries it out without the price check:

- `CLOSE` closes every position of the strategy.
- `CLOSE_BUY` closes the strategy's buy positions, and `CLOSE_SELL` its sell positions.
- `PARTIAL_BUY` closes one buy position, the first that the terminal lists, when two or more buy
  positions are open. When only one buy position is open, `PARTIAL_BUY` closes nothing.

When a close finds no position to close, as `PARTIAL_BUY` does with only one buy position open, the
desk logs `Nothing to close` with the strategy and the signal.

When the desk has handled a request that names a strategy and a direction, it returns `200`, whether
an order was placed or not. The response does not report whether an order was placed, because
neither signal source would use that information. The signal service never sends a signal again: by
the next try, the candle that the signal came from would be outdated. The notification service also
sends the signal of each notification only once, whether the desk responds or not. The desk's log
records whether an order was placed, or why the signal was skipped. When the terminal rejects an
order, the log records the request and the terminal's result on a `fail` line. When an error stops
the desk from handling a request, for example when the terminal returns no price for the symbol, the
desk returns `500` and logs `Exception on /order [POST]` on a `fail` line, followed by the error.
[Checking that it works](../../docs/operations.md#checking-that-it-works) in Operations shows the
log lines of a run.

The desk also returns `500` without an order while it cannot confirm that the terminal is signed in
to the account in the desk's settings. The error that the log shows after
`Exception on /order [POST]` then names the cause: `The terminal gives no account information`,
`The MetaTrader 5 terminal does not answer` or `The terminal is signed in to another account`. The
desk checks the account before it reads the strategy's positions, so in this case even an entry that
it would skip and a close that finds nothing to close return `500`. It also checks the account
before each order. If the check fails after some orders of a signal have been sent, for example
because a call to the terminal timed out, the desk returns `500` and sends none of the remaining
orders, and the positions that the sent orders opened or closed stay as they are. So after a `500`
with one of these errors, check the positions of the signal's strategy in the terminal: a complete
entry opens one position for each take profit in the strategy's table.
[MetaTrader 5](../../docs/security-design.md#metatrader-5) in the security design describes the
account check.

## Health check

`GET /health` reports whether the desk can trade at that moment. It returns `200` with
`{"status": "ok"}` when the terminal is connected to the broker, is signed in to the account in the
desk's settings and allows automated trading. Otherwise it returns `503` with one of four reasons:
`terminal disconnected`, `not logged in`, `signed in to another account` or `algo trading disabled`.
For example:

```json
{"status": "unavailable", "reason": "terminal disconnected"}
```

The condition on automated trading follows the Algo Trading button in the terminal's toolbar. While
the button is off, the terminal rejects every order that the desk sends. The health check therefore
reports `algo trading disabled` before a signal arrives, rather than after an order fails.

The supervisor script, [`Start_Pipeline.ps1`](../../scripts/Start_Pipeline.ps1), checks this
endpoint every 30 seconds by default and shows the reason as a Windows notification, as
[Desk health check](../../docs/operations.md#desk-health-check) in Operations describes. The
response never includes the account number or the server name, so neither appears in the
notification.

The notifications below came from a run on a demo account, with a desk that had no `mt5.path`, so
the terminal stayed closed until it was started again. First the terminal was closed. Later the
Algo Trading button was turned off, and then it was turned on again. Windows shows the newest
notification at the top.

<p>
  <img src="../../docs/images/health-alerts.png" alt="Supervisor notifications for a closed terminal, a disabled Algo Trading button and the recovery" width="300" height="397">
</p>

### When the terminal process ends

When the terminal process ends, for example because someone closes the terminal, the desk loses its
connection to the terminal, and the `MetaTrader5` package does not connect by itself to a terminal
that starts again. What the desk does then depends on whether its settings name the terminal with
`mt5.path`. The setting is in the settings file, or in the environment variable `MT5_PATH`, which
takes precedence over the file.

When the settings name the terminal, the desk notices that the terminal is gone at the next health
check or the next signal, whichever comes first. The desk then starts the terminal from the path and
signs in to the account of the desk's settings again. A health check does not wait for the new
connection: the desk answers `terminal disconnected` at once and connects in the background. So the
supervisor shows the alert, and at its next health check, up to 30 seconds later, it shows that the
desk is healthy again.

After the new connection, the health check reports the state of the started terminal. When the
Algo Trading button of that terminal is off, the health check answers `algo trading disabled`.
Turning the button on is then enough for the desk to trade again.

The desk uses a new connection only when the terminal is signed in to the account of the desk's
settings. When an attempt to connect fails, for this reason or another, the desk closes the
connection and tries again 30 seconds later. The desk log shows each step:

- `Lost the MetaTrader 5 terminal; connecting again` when the desk notices that the terminal is
  gone.
- `Connected to MetaTrader 5 again` when the desk uses a new connection.
- `Could not connect to MetaTrader 5 again:` followed by the reason, when an attempt fails.

An attempt that fails with the same reason as the attempt before it adds no line to the log. So
when the health check keeps answering `terminal disconnected`, and no `Connected to MetaTrader 5
again` line follows the latest `Could not connect` line, that line names the cause, even when the
line is old. The reason in that line mostly begins with one of three texts, and each needs its own
fix:

- `initialize failed`: the path does not lead to a terminal that starts. Check that `mt5.path`
  names the `terminal64.exe` of the terminal, and start that terminal by hand to see whether it
  starts.
- `login failed`: the terminal could not sign in to the account. The desk signs in without a
  password, so in the terminal, sign in to the account of the desk's settings with the password
  saved.
- `the terminal is not signed in to the account`: the terminal is signed in to another account.
  Sign the terminal in to the account of the desk's settings.

Any other reason is the name of an error, followed by the text of the error. Keep the reason and
the desk log, which are needed to find the cause, and restart the pipeline to try again.

When the settings do not name the terminal, the desk does not connect again, because the package
could start another installed terminal. The health check then answers `terminal disconnected`
until the desk is restarted, for example by restarting the pipeline.

While the desk connects again, a signal that arrives waits until the attempt ends, which can take
up to about 20 seconds. The signal service, however, waits for the answer of the desk only for
`desk.timeout` in its settings, 5 seconds by default, and it never sends a signal twice. When the
attempt succeeds within that time, the desk handles the signal as usual. Otherwise the log of the
signal service shows one of two lines for the signal:

- `Desk answered 500, <signal> not taken` when the attempt failed within that time. The desk sent
  no order for the signal, and this applies to close signals as well.
- `Desk not reachable, <signal> not sent` when the attempt was still running at that time. When
  the attempt then succeeds, the desk still handles the signal, so the order may have been sent
  although the line says `not sent`.

When the settings do not name the terminal, a signal fails at once with the `Desk answered 500`
line. So once the terminal works again, compare the open positions in the terminal with the
signals of both kinds of line: a close signal that failed leaves its position open.

When the settings of the desk name the terminal, closing the terminal does not stop trading,
because the desk starts the terminal again. The signal service, whose settings have an `mt5.path`
of their own, also starts the terminal again when it reads prices from the terminal for its
signals. To stop trading, turn off the Algo Trading button, or stop the pipeline with
`Stop_Pipeline.ps1`.

A terminal that runs but has lost its connection to the broker still responds to the desk, so the
desk does not connect again. The health check answers `terminal disconnected` in this case too, and
the terminal reconnects to the broker by itself. When the terminal does not reconnect, check the
network and the connection status of the terminal.

## The strategy table

The desk's [`strategies.toml`](strategies.toml) has one table for each strategy that may trade.
Each table is named after the strategy name that the signals carry. The table below lists the
keys that a strategy's table can use:

| Key | Meaning | Default |
|---|---|---|
| `volume` | Lots per position | required |
| `sides` | The entry signals the strategy trades, `BUY`, `SELL` or both. With both, an entry first closes the opposite side. | required |
| `take_profits` | One value per position opened on entry, in percent of price. `0` opens the position without a take profit. | `[0]`, one position without a take profit |
| `stop_loss` | Percent of price, applied to every position. `0` means no stop loss. | `0` |
| `closes` | The close signals the strategy accepts | none |

MALC is one of the strategies that the signal service runs. This is its table:

```toml
[MALC]
volume        = 2.0
sides         = ["BUY", "SELL"]
take_profits  = [5.0]
stop_loss     = 2.0
closes        = ["CLOSE_BUY", "CLOSE_SELL"]
```

For each MALC entry, the desk opens one position of 2 lots, with a take profit 5 % away and a stop
loss 2 % away. The `closes` key of the MALC table lets the desk also accept a `CLOSE_BUY` or
`CLOSE_SELL` signal for MALC from any signal source, which closes that side before the take
profit or the stop loss is reached. The signal service sends only
entries for MALC. A MALC position therefore ends at its take profit or its stop loss, or when an
entry on the opposite side closes it.

RSB, the other strategy that the signal service runs, also sends close signals for its positions:

```toml
[RSB]
volume        = 1.0
sides         = ["BUY"]
closes        = ["CLOSE_BUY"]
```

For each RSB entry, the desk opens one buy of 1 lot without a take profit or a stop loss, and a
`CLOSE_BUY` signal from the signal service closes it. The table lists only `BUY`, so the desk logs
and ignores a `SELL` signal for RSB.

The other tables in `strategies.toml` show the remaining combinations that the desk supports:
several take profits, a partial close, and closes for both sides without a take profit or a stop
loss. A new strategy is added as one more table under its own name.

The signal service and the desk are linked by the strategy name alone. A test in the signal
service runs each strategy of the signal service on the synthetic sample of the signal service,
and checks that the strategy has a table in the desk's `strategies.toml`. The same test checks
that the desk's table for each strategy accepts every direction that the strategy returned on that
sample.

The desk checks `strategies.toml` when it starts, so a mistake stops the desk before any order is
placed. The desk stops with a message that names the strategy when its table has a volume of zero or
less, an empty `sides`, an empty `take_profits`, a close signal that the desk does not know, or a
key that the desk does not know. A key spelt `stoploss`, for example, is reported and stops the
desk, instead of being ignored and leaving the positions without a stop loss.

## Configuration

The desk reads its settings from `config.toml` and from environment variables, which take precedence
over the file. git ignores `config.toml`, so the account details stay out of the repository.
[Configuration and secrets](../../docs/security-design.md#configuration-and-secrets) in the security
design describes how the desk reads the account number and the server name, and how they are kept
out of its log. To start a `config.toml`, copy [`config.example.toml`](config.example.toml).

The table below lists the settings, their environment variables and their defaults:

| Setting | Environment variable | Default |
|---|---|---|
| `mt5.account` | `MT5_ACCOUNT` | required |
| `mt5.server` | `MT5_SERVER` | required |
| `mt5.symbol` | `MT5_SYMBOL` | required |
| `mt5.filling_mode` | `MT5_FILLING_MODE` | `IOC`. The other values are `FOK` and `RETURN`. |
| `mt5.path` | `MT5_PATH` | none: the terminal that runs, or the one that the `MetaTrader5` package finds first |
| `server.host` | `TRADING_DESK_HOST` | `127.0.0.1` |
| `server.port` | `TRADING_DESK_PORT` | `5000` |
| `trading.max_price_deviation` | `TRADING_DESK_MAX_PRICE_DEVIATION` | `0.01` (percent) |

The desk does not start when the account number, the server name or the symbol is missing, when
the filling mode is not one of the three values, or when `max_price_deviation` is not above zero.
The message names the setting by its environment variable, such as `MT5_ACCOUNT`. The filling modes
that a symbol allows depend on the broker, and the terminal shows them in the symbol's
specification.

`mt5.path` is the path of the `terminal64.exe` of the terminal to use, the terminal that is signed
in to the account in `mt5.account`. The settings of the signal service have an `mt5.path` of their
own, and both should hold the same path, so that the desk and the signal service use one terminal.
When `mt5.path` is set, the desk starts that terminal and connects to it again after the terminal
process ends, as [When the terminal process ends](#when-the-terminal-process-ends) describes. An
empty value counts as no path.

## Setup and run

The desk needs Windows, a MetaTrader 5 terminal that is installed and signed in to the account,
and Python 3.11 or newer. The `MetaTrader5` package is installed on Windows only. On other
systems, the tests of the desk still run, but the desk cannot connect to a terminal.

Without `mt5.path`, the desk connects to the terminal that runs. When no terminal runs, the
`MetaTrader5` package starts the first terminal that the package finds. On a machine with more than
one MetaTrader 5 terminal, that terminal can belong to another broker, so on such a machine, set
`mt5.path` in the settings of both the desk and the signal service.

To set up the desk and start it, run these commands from the repository root:

```powershell
cd signal-pipeline/trading-desk

python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"

.venv\Scripts\python -m trading_desk
```

The desk reads two files: a settings file and a file of strategy tables. By default, these are
`config.toml` and `strategies.toml` in this folder. The options `--config` and `--strategies` point
the desk to other files, and so do the environment variables `TRADING_DESK_CONFIG` and
`TRADING_DESK_STRATEGIES`. An option takes precedence over its environment variable. When a file
named in either way does not exist, the desk does not start, and its message names the file.

In daily use, `Start_Pipeline.ps1` starts the desk first and then the signal sources. The script
restarts the desk or a signal source when it stops, and checks the desk's health, as
[Starting and stopping](../../docs/operations.md#starting-and-stopping) in Operations describes.

## Tests

The tests of the desk never connect to a terminal. A small fake of the `MetaTrader5` module,
`tests/fake_mt5.py`, records every order request instead, and each test checks the requests that
would have been sent.

Most of the tests are in `test_order_behavior.py`. Each item in its `SCENARIOS` list names a
strategy, a direction, the positions already open and the orders that should follow. For each
item, the test posts the signal to the desk's `/order` endpoint with Flask's test client, which
calls the desk in the same process without starting a server. The test then compares the recorded
orders with the expected ones. The scenarios cover entries, reversed entries (entries that first
close the opposite side), take profit and stop loss prices, closes and partial closes, and signals
that should place no order.

Further tests in `test_order_behavior.py` cover the price check. With the default limit of
0.01 %, they check that a price outside the limit is skipped and a price inside it is sent. They
also check a missing or invalid price, a price given as text, and that a sell is compared with the
bid. One test raises `max_price_deviation` in the settings and checks that a price outside the
default limit is then sent.

Other tests in the same file check how the desk handles the symbol in the terminal. A symbol missing
from the terminal's Market Watch is added there when the desk starts, and again before an order if
it was hidden after the start. A symbol already shown there is left as it is. When the terminal has
no symbol with that name, the desk stops at the start, or returns `500` without an order if the
symbol disappears from the terminal after the start. One more test sends two RSB entries at the
same time and checks that only the first one opens a position.

The last tests in `test_order_behavior.py` check the log. They expect one short line for each
position opened or closed, the reason when an entry is skipped, a line when there is nothing to
close, and neither the account number nor the server name in any line.

The other test files cover the rest of the desk:

- `test_app.py` checks that a malformed request never leads to an order. It also checks each
  response of the health check, and that the response includes neither the account number nor the
  server name.
- `test_strategies.py` covers reading and checking `strategies.toml`.
- `test_settings.py` covers `config.toml`, the environment variables that take precedence over it,
  the `secrets` argument of `load_settings`, which reads the account number and the server name, the
  filling mode and `max_price_deviation`.
- `test_main.py` checks the options and the environment variables that point the desk to other
  files.
- `test_contract.py` reads [`contract/signals.json`](../contract/signals.json), a file of example
  requests that the tests of the signal service and the notification service also read. One example
  is a notification that the notification service ignores, so it has no request. For each of the
  other examples, the test sends the request to the desk and checks that the orders match the
  orders written in the file.

To run the tests and the lint, run these commands from this folder:

```powershell
.venv\Scripts\python -m pytest
.venv\Scripts\python -m ruff check .
.venv\Scripts\python -m ruff format --check .
```

[`Test_Pipeline.ps1`](../../scripts/Test_Pipeline.ps1) runs these checks together with the checks
of the other components. CI runs them on pushes to `main` and on pull requests.
