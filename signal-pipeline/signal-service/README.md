# Signal service

The signal service decides when to trade. It reads closed candles from a market data source,
such as the MetaTrader 5 terminal, and runs its strategies each time a candle closes. A candle
holds the open, high, low and closing prices of one period, the candle length, such as one minute.
The candle closes when the period ends. When a strategy returns a direction, the service sends a
signal to the [trading desk](../trading-desk/README.md). A direction is either an entry, `BUY` or
`SELL`, or a close direction, such as `CLOSE_BUY` for closing the open buy positions. The desk's
README lists every direction. Each signal names the strategy, the direction and the closing price
of the candle. One service reads the candles of one symbol, and its strategies can use different
candle lengths, as [The parts of the service](#the-parts-of-the-service) and
[Settings](#settings) describe.

The service places no orders. The desk decides whether a signal becomes an order, and sets the
volume, the take profit and the stop loss. The service opens no port, and it handles no account
details and no API keys. The service is written in Python. In the code and in the log, a
candle is called a bar.

## How a candle becomes a signal

The service takes the same steps for every strategy that it runs:

1. When the service starts, it reads the recent closed candles from the source. The service uses
   these candles only as history for the strategies, and sends no signal for them.
2. The service then waits for each new candle to close. The new candles arrive one at a time, in
   the order they closed, and no candle arrives twice.
3. Each strategy states how many candles it needs (`bars_needed`), such as 22 for the MALC
   strategy described under [Strategies](#strategies). Each time a candle closes, the service gives
   each strategy exactly that many of the latest candles. The history from step 1 counts among
   these candles. While fewer candles are available, the service does not run the strategy. When
   the history from step 1 is too short for a strategy, the service logs a line when it starts,
   with the number of candles the strategy needs and the number available.
4. The strategy returns a direction or nothing.
5. The service turns a direction into a signal, priced at the close of the candle. This freshness
   check follows: when more than one candle length has passed since the candle closed, the service
   drops the signal and logs a warning. The check keeps an outdated price from turning into an
   order. The current time is taken from the clock of the PC for the MetaTrader 5 feed, from the
   time that Bybit sends for the Bybit feed, and from the replay's own time for the replay feed, as
   described under [Market data sources](#market-data-sources).
6. The service posts the signal as JSON to the desk's `POST /order` endpoint.

When the connection between the service and the source drops, the service reads the candles it
missed once the connection is back. To catch up, the feed reads as many of the latest candles as
the strategy that needs the most among the strategies of that feed, plus one for the candle that
is still forming. When the break lasted longer than these candles reach back, the oldest missed
candles stay out, and the log warns that some candles were missed. The missed candles that come
back are new candles, not history, so the service runs the strategies on them and the freshness
check of step 5 applies to their signals. A signal from a candle that closed at most one candle
length ago is still sent, and the signals of older candles are dropped. While a market is closed,
no candles form at the source, and the service does not fill the gap with invented candles.

When the desk cannot be reached, or returns an HTTP error status, the service logs one warning line
for that signal and does not send it again. By the next try, the candle that the signal came from
would be outdated. The signals of later candles are sent as usual.

When a strategy raises an error on a candle, the service logs the error and runs the other
strategies on that candle. The failing strategy runs again on the next candle. When the strategies
that share a candle length take longer than a tenth of that length on one candle, the log warns and
names the slowest strategy.

## The parts of the service

The code is split into four layers, and each layer has one job:

- **core** holds the candle, the signal and the runner, which takes the steps above. The runner
  keeps the latest candles in a candle window, and passes each signal through the freshness check
  of step 5. The core also defines three ports, which are interfaces: the feeds implement
  `CandleFeed`, the strategies implement `Strategy`, and the senders implement `SignalSender`. The
  core uses only the Python standard library.
- **strategies** holds the strategy plugins and `STRATEGIES`, which finds each plugin by its kind,
  such as `MALC`. A plugin works only on the candles it is given, and does not use a source, the
  desk or the network.
- **feeds** reads the candles. Each feed is an adapter for one market data source behind the
  `CandleFeed` port. The service comes with feeds for MetaTrader 5, Bybit and a CSV replay.
  [Market data sources](#market-data-sources) describes how more are added.
- **senders** delivers the signals. Each sender is an adapter for one destination behind the
  `SignalSender` port. The only destination is the trading desk, and only the desk's sender builds
  the desk's JSON format.

The diagram below follows the candles and the signals through the layers, from the market data
source to the desk. The core passes the candles to the strategies and takes their directions back:

```mermaid
flowchart LR
    SRC["Market data source<br/>e.g. MetaTrader 5"] --> FEEDS["feeds"]
    FEEDS -- "closed candles" --> CORE["core"]
    CORE -- "candles" --> STRAT["strategies"]
    STRAT -- "directions" --> CORE
    CORE -- "signals" --> SEND["senders"]
    SEND -- "POST /order" --> DESK["Trading desk"]
```

The strategies, feeds and senders layers import the core and never import each other. A test reads
the imports of every module and fails when a module breaks this rule or when the core imports
anything outside the standard library. Three files belong to no layer and import all four layers:
`settings.py`, `strategy_table.py` and `__main__.py`. They read `config.toml` and
`strategies.toml`, and build the service from the layers.

One service can run strategies of different candle lengths, such as one strategy on one-minute
candles and another on four-hour candles. The service then starts one feed and one runner for each
candle length. Each runner runs in a thread of its own, reads from its own feed and takes the steps
above. The strategies that share a candle length share that feed and that runner. Each feed waits
for the close of its own candles, so a strategy on four-hour candles runs only when a four-hour
candle closes. In step 1, each feed reads as many closed candles as the strategy that needs the
most among the strategies of that feed. A runner does not wait for the other runners before it
sends a signal. When two runners send at the same moment, the desk handles the two requests one
after the other.

For the MetaTrader 5 feed, the candles follow the time zone of the broker's server: four-hour
candles start at 00:00, 04:00, 08:00 and so on, and daily candles start at 00:00. The log gives the
candle times in UTC, which can differ from these server times. A test builds the service with
strategies on two candle lengths, and checks that the service makes two runners whose MetaTrader 5
feeds share one connection. No test runs the two runners at the same time. A replay file holds
candles of one length only, so with the replay feed the service stops at the start with an error
when the strategies use more than one candle length.

## Market data sources

Each feed reads one symbol at one candle length, and gives the candle times in UTC. The feed tests
in `tests/test_feed_contract.py` run in the same way against every feed. The feed tests check that
the history holds the newest closed candles, oldest first, and that the new candles follow the
history with none missing and none repeated. The feed tests also check that a feed keeps a stretch
without candles as a gap, and that a feed which loses its source and gets it back neither loses nor
repeats a candle.

**MetaTrader 5** (`mt5`) reads from a terminal that is already running and signed in to the broker,
through the `MetaTrader5` Python package, so the feed needs no login details. The feed sleeps until
the next candle should have closed by the clock of the PC. The feed then waits `mt5.grace` seconds
more, 2 seconds by default, for ticks (price updates from the broker) that reach the terminal late.
After that wait, the feed reads the newest candles from the terminal once. Among these candles, a
candle that has a newer candle after it has closed. The newest candle has no candle after it, so
the feed judges its close by the clock of the PC. Its close is therefore not delayed when no tick
arrives at the start of the next candle.

The terminal keeps its candles in the time zone of the broker's server, which depends on the broker
and on daylight saving time. The feed works out the offset to UTC from new ticks that it sees
arrive, or takes the offset from `mt5.server_utc_offset` in the settings. The same ticks show how
far the clock of the PC is from the server's clock. The feed keeps the last five differences, and
the log warns when their middle value is more than two seconds either way, because the feed judges
the close of the newest candle by the clock of the PC.

When the service starts, the terminal must know the symbol in `mt5.symbol` and show it in its
Market Watch. Otherwise the service stops at the start, and the log names the symbol, such as
`XAUUSD is not known to the terminal` or `XAUUSD is not shown in Market Watch of the terminal`.
When the terminal cannot be reached, the feed tries again, after one second at first and after
twice as long each time, up to one minute. When the service runs several candle lengths, the
MetaTrader 5 feeds of those lengths share one connection to the terminal.

**Bybit** (`bybit`) reads public spot candles, which can be read without an account or a key. The
feed first fetches the recent candles over
[REST](https://bybit-exchange.github.io/docs/v5/market/kline), and then follows the public
[WebSocket stream](https://bybit-exchange.github.io/docs/v5/websocket/public/kline). In the stream,
Bybit marks each candle as closed, so the Bybit feed does not judge a close by a clock. Both are
described in the [Bybit API documentation](https://bybit-exchange.github.io/docs/v5/intro). When
the service runs several candle lengths, each Bybit feed opens a WebSocket connection of its own.

The Bybit feed keeps to the limits that Bybit publishes. The feed sends a ping message on the
WebSocket every 20 seconds. After a lost connection, the feed waits one second before the first new
try and twice as long before each further try, up to one minute. After a `403` response, the feed
sends no request for ten minutes. The feed sends `signal-service/1.0.0` in the User-Agent header.
The feed does not store or pass on the data, and it does not measure the speed or availability of
Bybit's service.

The Bybit feed runs only when `feed.kind` chooses it, and it needs the `websockets` package. Bybit's
terms apply to the use of its data, and Bybit's services are not available in every country.

**Replay** (`replay`) plays a CSV file of candles, at the speed set by `replay.speed`. The replay
keeps its own time: the close of the newest candle it has handed to the runner. When the file ends,
the service stops. The replay feed is used by the tests and for running the service without a live
market data source. The file in [`samples/`](samples/), called the synthetic sample here, is made
from a sine curve and does not come from any market.

A new source can be added in four steps. The core uses a feed only through the `CandleFeed` port,
and the strategies never use a feed, so only the files in these steps change:

1. Write a class in `signal_service/feeds/` with an `interval` attribute, a `history(count)` method
   and a `closed_bars()` method. The class turns the source's candles into closed candles in UTC,
   oldest first.
2. Add the name of the source to `FEEDS` in `signal_service/settings.py`, and a settings class for
   its own table in `config.toml`, such as the one for `[bybit]`.
3. Add a case for the source to `open_feed` in `signal_service/__main__.py`.
4. Add an entry for the new feed to `FEEDS` in `tests/test_feed_contract.py`, so that the feed
   tests run against it as well.

Whether another source can be used is decided by the terms of its provider. Some providers do not
allow their data to be stored, passed on or used for automated trading.

## Strategies

The strategies that the service runs are listed in
[`signal-service/strategies.toml`](strategies.toml), with one table for each strategy, named after
the strategy. The service and the desk are linked by the strategy name alone. Each name must also
have a table in [`trading-desk/strategies.toml`](../trading-desk/strategies.toml), which sets the
volume, the take profit and the stop loss. A test runs each strategy on the synthetic sample and
checks that the desk's file has a table for the strategy. The same test checks that the desk's table
lists every direction that the strategy returned on the sample.

The `strategies.toml` of this service runs two strategies on one-minute candles:

```toml
[MALC]
kind      = "MALC"
interval  = "1m"
inputs    = { fast = 9, slow = 21 }

[RSB]
kind      = "RSB"
interval  = "1m"
inputs    = { length = 14, oversold = 30.0, overbought = 70.0, warmup = 100 }
```

The name of a table is the strategy name that the signals carry. `kind` picks the plugin,
`interval` sets the candle length (`1m`, `5m`, `15m`, `30m`, `1h`, `4h` or `1d`), and `inputs` are
passed to the plugin. The same kind can therefore run more than once, under different names with
different inputs or candle lengths. For example, a second table named `MALC_4H`, with
`kind = "MALC"`, `interval = "4h"` and its own `inputs`, runs MALC on four-hour candles next to the
`MALC` table. The desk tells strategies apart by name only, so the desk's `strategies.toml` then
needs a `[MALC_4H]` table too. The plugins have no
default inputs, so every input must be written in the table. The service reads the file when it
starts. The service stops with a message that names the strategy
when a table has an unknown key, when `kind` or `interval` is missing or unknown, or when an input
is missing or out of range.

Moving Average Line Cross (`MALC`) compares two simple moving averages of the closing prices, over
`fast` and over `slow` candles. When the fast average crosses above the slow one between the candle
before and the newest candle, MALC returns `BUY`. When the fast average crosses below the slow one,
MALC returns `SELL`. A cross needs the averages of the candle before as well, so MALC needs
`slow + 1` candles.

RSI Buy (`RSB`) works out the relative strength index (RSI) of the closing prices over `length`
candles, with Wilder's smoothing. RSB compares the RSI of the newest candle with the RSI of the
candle before. When the RSI crosses above `oversold`, RSB returns `BUY`. When the RSI crosses below
`oversold`, or crosses above `overbought`, RSB returns `CLOSE_BUY`.

Wilder's smoothing builds each RSI value on the value before, so an RSI worked out over a few
candles differs from an RSI worked out over a long history, such as the RSI that a chart shows. RSB
therefore works out a first RSI value from `length` price changes, which take `length + 1`
candles, and then smooths that value over `warmup` more candles, up to the newest candle. In
total, RSB needs `length + warmup + 1` candles, and the last two RSI values are those of the
candle before and of the newest candle. With the inputs above, the RSI of RSB on each candle of
the synthetic sample stays within 0.05 RSI points of the RSI worked out over all candles of the
sample up to that candle.

A strategy keeps no state, so RSB does not know whether a buy position is open. RSB can return
`CLOSE_BUY` with no position open, and the desk then logs that there is nothing to close.

A new kind of strategy is added in five steps:

1. Write a class in `signal_service/strategies/` with a `kind` class attribute, a `name`, a
   `bars_needed` property and a `decide(bars)` method. The service sets `name` to the name of the
   table. `decide` receives exactly `bars_needed` of the newest closed candles, oldest first, and
   returns a direction or `None`. The class must keep no state, so that the same candles always
   give the same direction.
2. Add the class to `STRATEGIES` in `signal_service/strategies/__init__.py`. The service finds
   plugins through this list only. A table in `strategies.toml` names a kind, never a module path,
   so the file cannot make the service load other code.
3. Add a test file for the kind, such as `tests/test_rsb.py`, which checks on synthetic candles
   where the plugin returns each direction.
4. Add a table for the strategy to this service's `strategies.toml`, and a table with the same name
   to the desk's `strategies.toml`.
5. Add the same name to the `STRATEGIES` list in the analytics notebook, as
   [Adding a strategy](../analytics/README.md#adding-a-strategy) in the analytics README describes.
   The analytics notebook compares the closed trades of the strategies in this list, and a test of
   Analytics checks that the list holds every strategy in the desk's `strategies.toml`. The trades
   of the new strategy are then part of the comparison.

The tests in `tests/test_strategy_contract.py` run for every table in this service's
`strategies.toml`, including the check against the desk's file. A new table for an existing kind
therefore needs no new test code.

## Settings

The service reads its settings from `config.toml` and from environment variables, which take
precedence over the file. git ignores `config.toml`. To start a `config.toml`, copy
[`config.example.toml`](config.example.toml). Each setting has an environment variable named
`SIGNAL_<TABLE>_<KEY>`, such as `SIGNAL_FEED_KIND` for `kind` in the `[feed]` table. Without a
`config.toml`, the service reads the environment variables alone.

The table below lists every setting in `config.toml`:

| Setting | Default | Meaning |
|---|---|---|
| `feed.kind` | none, required | The market data source: `mt5`, `bybit` or `replay` |
| `mt5.symbol` | none, required for `mt5` | The symbol as the terminal names it |
| `mt5.path` | the terminal that the `MetaTrader5` package finds first | The path of the terminal's `terminal64.exe` |
| `mt5.grace` | `2` | Seconds to wait after a candle should have closed, for ticks that arrive late |
| `mt5.server_utc_offset` | learned from new ticks | Hours that the time zone of the broker's server is ahead of UTC, negative when it is behind |
| `bybit.symbol` | none, required for `bybit` | The spot symbol as Bybit names it |
| `replay.path` | none, required for `replay` | The CSV file, relative to the folder of the settings file that the service reads |
| `replay.speed` | `1` | The replay speed as a multiple of real time; `0` sends the candles without waiting |
| `desk.url` | `http://127.0.0.1:5000/order` | The desk's order endpoint |
| `desk.timeout` | `5` | Seconds to wait for the desk's response |

The service checks the settings when it starts, so a mistake stops the service before any signal
is sent. An unknown table or setting, a missing required setting, text where a number belongs and a
value out of range each stop the service with a message. The message names the setting both as
`config.toml` writes it and as an environment variable, such as `mt5.grace (SIGNAL_MT5_GRACE)`.

One service reads one symbol, the one in `mt5.symbol` or in `bybit.symbol`, and all its strategies
run on the candles of that symbol. The replay feed has no symbol setting and plays the candles that
its file holds. The request format that the service and the desk share, shown in
[`contract/signals.json`](../contract/signals.json), has no field for a symbol. The desk therefore
trades the symbol in the desk's own `config.toml`. [Setting up](../../docs/operations.md#setting-up)
in Operations explains how the symbol that the service reads relates to the symbol that the desk
trades.

Strategies on a second symbol therefore need a second desk and a second signal service, each with
its own settings file. The second desk's file names the second symbol in `mt5.symbol`. The second
service's file names it in the symbol setting of the feed that the service reads, `mt5.symbol` or
`bybit.symbol`, which [Settings](#settings) lists. The second service also has its own strategy
file, given with `--strategies`. A definition file of `Start_Pipeline.ps1` lists such pairs. The
supervisor then starts and restarts every desk and signal service in the file, and it gives each
desk its address and each signal service the address of its desk, as
[Running more than one desk](../../docs/operations.md#running-more-than-one-desk) in Operations
describes.

## Running the service

The service needs Python 3.11 or newer. The `MetaTrader5` package is installed on Windows only.
The `bybit` extra installs the `websockets` package. The Bybit feed needs this package when it runs,
and the type check with mypy needs it with any feed, because mypy also checks the code of the Bybit
feed. To set up the service and start it, run these commands from this folder:

```powershell
python -m venv .venv
.venv\Scripts\pip install -e ".[dev,bybit]"
.venv\Scripts\python -m signal_service
```

The service reads two files: `config.toml` for the settings and `strategies.toml` for the
strategies. By default, both files are in this folder. The option `--config` or the environment
variable `SIGNAL_CONFIG` points the service to another settings file, and the option `--strategies`
or the environment variable `SIGNAL_STRATEGIES` to another strategy file. An option takes
precedence over its environment variable, and both take precedence over the default file. When a
file named in either way does not exist, the service does not start. To run groups of strategies in
separate processes, start one service for each group, and give each service its own strategy file.

The option `--heartbeat` or the environment variable `SIGNAL_HEARTBEAT` names a heartbeat file,
whose modified time the service updates about every 10 seconds while each of its runners waits for a
candle or works on one. By default, and when the value is empty, the service writes no heartbeat
file. The supervisor gives each signal service that it starts a heartbeat file and restarts the
service when the file stops changing, as
[Heartbeat files](../../docs/operations.md#heartbeat-files) in Operations describes.

The service stops when any of its feeds ends, as a replay does at the end of its file, or when a
feed fails with an error. In daily use, the supervisor script
[`Start_Pipeline.ps1`](../../scripts/Start_Pipeline.ps1) starts the service after the desk, and
starts the service again when it stops, as
[Starting and stopping](../../docs/operations.md#starting-and-stopping) in Operations describes.

Each log line starts with the date and time of the PC and a four-letter level, such as `info` or
`warn`. A candle is named by its opening time in UTC. The lines below came from a replay of the
synthetic sample at speed 0. For this run, `desk.url` pointed to a small local server on port 5055,
which accepted every signal in place of the desk:

```text
11-25 12:34:19.204 info  Running MALC, RSB on 1m replay bars, sending to 127.0.0.1:5055
11-25 12:34:19.248 info  Sent MALC BUY at 2000.0 for the 02:00 UTC bar
11-25 12:34:19.281 info  Sent RSB CLOSE_BUY at 2001.55 for the 02:02 UTC bar
11-25 12:34:19.300 info  Sent MALC SELL at 2000.0 for the 02:20 UTC bar
11-25 12:34:19.330 info  Sent RSB CLOSE_BUY at 1998.45 for the 02:22 UTC bar
11-25 12:34:19.364 info  Sent RSB BUY at 1995.95 for the 02:34 UTC bar
```

When the desk cannot be reached, the service logs one warning for each signal in place of the
`Sent` line:

```text
11-24 19:29:59.199 warn  Desk not reachable, MALC BUY at 2000.0 not sent
```

## Tests

The tests do not need a MetaTrader 5 terminal, a connection to Bybit, or the `MetaTrader5` and
`websockets` packages. One test starts a small HTTP server on `127.0.0.1`, and no test connects to
another machine. To run the tests, run this command from this folder:

```powershell
.venv\Scripts\python -m pytest
```

In the tests of the MetaTrader 5 and Bybit feeds, test doubles take the place of the terminal and of
Bybit. The test doubles are in `tests/fake_mt5.py` and `tests/fake_bybit.py`, and they return data
in the formats that the `MetaTrader5` package documentation and the Bybit API documentation
describe. All candles in the tests, including the synthetic sample, come from formulas, so no real
market data is kept in the repository.

The tests cover the parts of the service as follows:

- The feed tests described under [Market data sources](#market-data-sources) run against every
  feed. Further tests for each feed check its own behaviour, such as the server time of the
  MetaTrader 5 feed, and the ping and the `403` wait of the Bybit feed.
- The tests of the core check the candle window, the freshness check and the runner. The runner
  tests include a strategy that fails, and a candle on which the strategies take too long.
- The test file of each kind checks where its plugin returns each direction. The tests in
  `tests/test_strategy_contract.py` check, for every strategy in this service's `strategies.toml`,
  that the strategy returns a direction or nothing, gives the same direction for the same candles,
  and leaves the candles unchanged.
- Further tests check the settings, the reading of `strategies.toml` and the import rules between
  the layers.
- The request that the desk's sender builds is checked against
  [`contract/signals.json`](../contract/signals.json), a file of example requests that the tests of
  the desk and of the [notification service](../notification-service/README.md) also read.
- One test runs the service on the synthetic sample and checks the signals that the small HTTP
  server on `127.0.0.1` receives.

[Testing and CI](../../docs/testing.md) describes how to run all the checks of the repository, how
to fix a check that fails, and what CI runs.

MetaTrader and MQL5 are registered trademarks of MetaQuotes Ltd. Bybit is a trademark of its
owner. This project is not affiliated with or endorsed by either company.
