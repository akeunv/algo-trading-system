# Architecture

English | [한국어](architecture.ko.md)

The system has two parts that meet at the same MetaTrader 5 terminal. The first is the signal
pipeline, which turns closed candles into orders without anyone at the keyboard. In this pipeline,
the signal service, written in Python, reads candles and sends the signals of its strategies to the
trading desk, a small local web service that places the orders in the terminal. The second part is
a set of MetaTrader 5 tools that run inside the terminal: the grid engine, which places and manages
a grid of orders, its simulator, a trading panel and other strategy expert advisors. The
[Pine scripts](../pine/README.md) belong to neither part, because they are written for TradingView
charts and the strategy tester.

This document describes how the components connect: what each component passes to the next, and
where the same code runs in different places. Each component README describes how its own
component works inside.

With the default settings, everything runs on one Windows machine, in the session of the user who is
signed in, and no component listens for connections from outside the machine. The only connection
that leaves the machine by default is the one from the MetaTrader 5 terminal to its broker. When a
public market data source, such as Bybit, is chosen in the signal service's settings, the signal
service also connects to that source.
[No port open to the outside](security-design.md#no-port-open-to-the-outside) in the security design
explains what changes when the desk's address is set to something other than its default,
`127.0.0.1`.

The diagram below shows the whole system. The feed selection in the signal service's settings picks
one source of candles, the terminal by default, and only closed candles reach the service's
strategies. The inner box holds what the supervisor, `Start_Pipeline.ps1`, starts and restarts: the
signal service with its feed selection, the notification service and the desk. The solid lines are
the default paths. The dotted lines are optional paths, used only when they are chosen in the
settings or in the supervisor's `-sources` parameter, which "Keeping it running" below describes:

```mermaid
%%{init: {"flowchart": {"curve": "linear"}}}%%
flowchart LR
    PMD["Public market data<br/>e.g. Bybit"]

    subgraph PC["Windows machine"]
        subgraph SUP["Run by Start_Pipeline.ps1"]
            FS{{"Feed selection<br/>set in config"}}
            SS["Signal service<br/>Python"]
            NS["Notification service<br/>.NET worker"]
            TD["Trading desk<br/>Flask, 127.0.0.1 by default"]
        end
        APP["Source app"]
        AN["Analytics<br/>notebook"]
        MT5["MetaTrader 5 terminal<br/>Grid_Auto, strategy EAs,<br/>trading panel, simulator"]
        DB[("SQLite<br/>candles and results")]
    end

    BRK["Broker"]

    PMD -. "candles" .-> FS
    FS -- "closed candles" --> SS
    SS -- "POST /order" --> TD
    APP -. "Windows<br/>notification" .-> NS
    NS -. "POST /order" .-> TD
    TD -- "MetaTrader5 package" --> MT5
    MT5 -- "candles" --> FS
    MT5 -- "trade history" --> AN
    MT5 <-- "simulator" --> DB
    MT5 <--> BRK
```

## The signal pipeline

A signal passes through four steps, and each step has one job. The first two steps happen inside
the signal service: a feed reads closed candles from a market data source, and a strategy decides
from those candles when to trade. The trading desk then decides whether the signal becomes an
order, and with what volume and exits. Last, MetaTrader 5 executes the order.

The signal service reads from one market data source, which is chosen in its settings. By default
the source is the same MetaTrader 5 terminal that executes the orders, and a public source, such as
Bybit, can be chosen instead. The diagram below follows one closed candle until it becomes an
order:

```mermaid
sequenceDiagram
    participant F as Market data source<br/>(e.g. MetaTrader 5)
    participant S as Signal service
    participant D as Trading desk
    participant M as MetaTrader 5

    F->>S: a closed candle
    S->>S: give each strategy the candles it needs
    S->>S: drop the signal if its candle closed too long ago
    S->>D: POST /order with strategy, direction and price
    D->>D: look up the strategy in strategies.toml
    D->>M: read positions and the current price
    alt entry
        Note over D,M: skip if already in position or the price moved too far
        D->>M: close the opposite side if the strategy trades both, then open
    else close signal
        D->>M: close the positions the signal names
    end
```

**The message.** A signal source is a process that sends signals to the desk: the signal service, or
the optional notification service described below. Every signal source sends the desk the same small
JSON message, and this message is the only contract between the signal sources and the desk. The
message holds the strategy name, a direction such as `BUY` or `CLOSE_BUY`, and a price, which the
desk compares with the broker's current price before it opens a position. The signal service sends
the closing price of the candle that gave the signal, and the notification service sends the price
written in the notification, when the notification has one. Inside the signal service, only the
module that posts to the desk builds the message, and the desk checks each message when it arrives.

The contract is also written down as examples in
[`contract/signals.json`](../signal-pipeline/contract/signals.json). Each example gives a signal,
the request that should reach the desk for that signal, and the orders that the desk should place.
The tests of the signal service, the notification service and the desk all read this file. So
when one of these components changes the message in a way that the other two do not expect, a test
fails.

**Where the rules live.** The rules of a strategy are split between two strategy tables, one for
the signal service and one for the desk. The signal service's `strategies.toml` holds what the
strategy needs to decide: its kind, which picks the code that decides, its candle length and its
inputs. The desk's `strategies.toml` holds what the desk needs to trade: the volume, whether the
strategy buys, sells or does both, the take profits and the stop loss, and the close signals that
the desk accepts. The strategy name is the only key that the two tables have in common, so the
tables can drift apart without either file showing it. A test of the signal service therefore
checks that the desk's table has each strategy that the service runs, and that the desk's table
accepts every direction that the strategy sends.

**Strategies.** Each strategy is a plugin behind one interface, called the `Strategy` port in the
code, so the signal service calls every strategy in the same way. The service comes with two
strategies, Moving Average Line Cross (MALC) and RSI Buy (RSB). MALC sends both buy and sell entries
and leaves the exits to the desk, while RSB only buys and sends its own close signals.
[Strategies](../signal-pipeline/signal-service/README.md#strategies) in the signal service README
describes each strategy and how another kind of strategy is added.

**Market data sources.** Each feed is a plugin behind one interface, the `CandleFeed` port, so the
rest of the signal service handles the candles of every source in the same way. The service comes
with three feeds: MetaTrader 5, the public spot candles of Bybit, and a CSV replay for the tests and
local checks. [Market data sources](../signal-pipeline/signal-service/README.md#market-data-sources)
in the signal service README describes each feed and how another source is added.

**The optional notification service.** Some desktop apps can report an event only by showing a
Windows notification. The notification service reads these notifications on the machine and posts
the ones that carry a signal to the desk, in the same JSON message as the signal service. The
notification service holds no strategy rules and opens no port, and the supervisor starts it only
when the `-sources` parameter names it.
[No inbound endpoint](security-design.md#no-inbound-endpoint) in the security design explains why
this route was chosen.

**Keeping it running.** The supervisor, `Start_Pipeline.ps1`, keeps the desk and the signal sources
running. It starts the desk first and then the signal sources named by its `-sources` parameter, by
default the signal service, and it starts again any process that stops. Each time a process stops
again soon after it starts, the supervisor waits longer before the next start. The supervisor also
asks the desk's `/health` endpoint at regular times whether the terminal is connected, signed in and
allowed to trade automatically, and it restarts the desk when the desk stops responding. It also
restarts a signal source that stops updating its heartbeat file, a file whose modified time the
source updates while it runs. When the desk cannot trade, a signal source is stuck or a process
keeps restarting, the supervisor raises a local alert, shown as a Windows notification.
[Starting and stopping](operations.md#starting-and-stopping) in Operations gives the intervals, the
restart delays and the parameters that change them. The supervisor can also be given a file that
lists several desks, each with its own signal sources, such as one desk for each symbol. It then
starts and restarts every desk and signal source in the file, and checks the health of every desk.

`Register_Pipeline_Task.ps1` registers the supervisor as a scheduled task that starts when the user
signs in. A scheduled task is used rather than a Windows service because the notification service
can read notifications only in the session of the user who receives them.
[How it runs and is supervised](security-design.md#how-it-runs-and-is-supervised) in the security
design describes how the task runs.

**Looking back.** After the trades are closed, the analytics notebook reads them from the
MetaTrader 5 history. The desk writes the strategy name into the comment of each order, so the
notebook can group the trades by strategy and compare the strategies.

## The MetaTrader 5 tools

The tools on this side are written in MQL5 and run inside the terminal, and most of them share one
engine. Each time the engine runs, it takes the same fixed sequence of steps, called a round:

```mermaid
flowchart LR
    I["indicate"] --> C["calculate"] --> P["produce"] --> V["validate"]
    V --> MP["map"] --> S["send"] --> U["update"] --> PR["print"]
```

All the state of a round is kept in one `Model`. Besides the market data, the account and the input
settings of the grid, the `Model` holds two tables of functions. The first table holds the steps of
the round, and each strategy fills it in with its own functions. The second table, called `api`,
holds the functions that reach the broker and the price history. The broker functions read the
market price, the orders and the positions, send a trade request and update a position. The history
functions read past candles, the average true range and the exponential moving average as they were
at a reference time, which is the current time by default.
[The grid engine](../mt5-tools/README.md#the-grid-engine) in the MetaTrader 5 tools README describes
what each step of the round does.

The engine reaches the broker and the price history only through the `api` table. So the same
strategy code can run in three places, each with its own functions in the `api` table:

```mermaid
flowchart TB
    ENG["Engine and grid strategy"] --> API{{"Model.api"}}
    API --> LIVE["Live terminal<br/>API_Service_Receiver, Sender, Updater"]
    API --> SIMB["Simulator<br/>Simulated_Broker, orders in memory"]
    API --> STUB["Tests<br/>stubs with fixed data"]
```

**Live.** `Grid_Auto` fills the `api` table with functions that call the terminal, and it runs one
round on each timer event. These functions are in `API_Service_Receiver`, `API_Service_Sender` and
`API_Service_Updater`. Like `Grid_Auto`, the two dry-run services, `Simulation_Accumulation` and
`Simulation_Ride`, read the current prices in the terminal. But each dry-run service only prints the
grid that the strategy in its name would place, and sends no order.

**Simulated.** The simulator first stores candles from the terminal's price history in a local
SQLite database of candles. It then replays these stored candles one by one through the same engine
with `Simulated_Broker`, which keeps the orders and the positions in memory. The stored candles only
drive the rounds. Strategies that use the history functions, such as `Grid_Angle`, read their past
candles and indicators from the terminal's own price history, as it was at the time of the replayed
candle. The simulator tries every combination of the given input ranges and writes the result of
each combination to a second SQLite database of results. Both databases hold only candles and
simulated results, with no account details, and they stay on the machine.

**Tested.** The MQL5 tests fill the `api` table with stubs that return fixed data, so the engine
and the strategies are checked without an account or a live price.

The trading panel and the other strategy expert advisors do not run the rounds of the engine.
Instead, they use the shared helpers for orders, indicators and formatting, and a few of them also
use the indicator classes of the engine.

## Configuration and data

Settings are kept apart from the code, and anything that belongs to one machine or one account
stays out of the repository. The table below shows where each kind of setting and data is kept,
and whether it is in the repository:

| Item | Where it is kept | In the repository |
|---|---|---|
| Strategy tables | `signal-service/strategies.toml` and `trading-desk/strategies.toml` | Yes |
| Signal service settings | `config.toml` or environment variables | Only `config.example.toml` |
| Desk settings and account | `config.toml` or environment variables | Only `config.example.toml` |
| Notification service settings | `appsettings.json`, environment variables or arguments | Yes, with no source app set |
| MetaTrader paths for the PowerShell scripts | Environment variables | No |
| Candle and simulation databases | The terminal's `MQL5\Files` folder | No |
| Logs | `logs/` by default | No |

## Testing

CI tests every component on each push to `main` and each pull request, except the MQL5 programs, of
which CI checks only the format. `Test_Pipeline.ps1` runs the same checks as CI on the local
machine, so it also checks only the format of the MQL5 programs. The MQL5 programs are built with
`Build_MQL5.ps1` and tested by running the `Run_Tests` script in the terminal, because the compiler
comes with the MetaTrader 5 terminal and the tests run inside the terminal.
[Testing and CI](testing.md) describes how to run the checks, how to fix a check that fails, and
what CI runs.

MetaTrader and MQL5 are registered trademarks of MetaQuotes Ltd. Bybit is a trademark of its
owner. This project is not affiliated with or endorsed by either company.
