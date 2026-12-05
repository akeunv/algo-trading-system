# Algo Trading System

English | [한국어](README.ko.md)

[![CI](https://github.com/akeunv/algo-trading-system/actions/workflows/ci.yml/badge.svg)](https://github.com/akeunv/algo-trading-system/actions/workflows/ci.yml)

A personal algorithmic trading system that runs on one Windows machine. It has two parts: a signal
pipeline that turns market data into orders, and a set of grid trading tools that run inside
MetaTrader 5, the trading platform that connects to the broker. Grid trading places orders at fixed
price steps.

The system runs strategies by fixed rules without anyone watching. The strategies are tested like
the rest of the code, and the inputs of the grids are chosen by simulating them on past prices.

> **Disclaimer:** This repository is for education and portfolio purposes only. It is not
> investment advice. Nothing here is a recommendation to buy or sell any financial instrument.
> Trading involves a risk of loss. The software is provided as is, without any warranty, and
> anyone who runs it does so at their own risk.

The repository shows the design, testing and operation of the system, not trading results. It is
written in Python, C# on .NET 10, MQL5 and PowerShell, with Pine Script for TradingView.

This repository is a cleaned-up copy of a private project that has been built and used since March
2024, as [About this repository](#about-this-repository) explains.

## Highlights

- **No port open to the outside.** The trading desk, which places the orders, is the only part that
  accepts requests, and by default it accepts requests only from that same machine.
- **Runs unattended.** A supervisor restarts the desk and the signal service when they stop or stop
  responding, and raises a local alert, shown as a Windows notification.
- **Tested without a broker.** Test doubles stand in for MetaTrader 5 and the market data sources.
- **One engine for live trading, simulation and tests.** The grid strategies run unchanged in all
  three.
- **Checked on every change.** CI runs format checks, tests and a secret scan, and the Python and
  .NET code has a 90% line coverage gate.

## How it works

The recording below shows the signal pipeline on a demo account, with the quiet minutes cut out.
When a candle (one price bar on the chart) closes after the two moving averages have crossed, the
Moving Average Line Cross (MALC) strategy returns a new direction, and the trading desk turns the
position around. On the left is the MetaTrader 5 terminal, with the chart and the open position. On
the right is a console window. Its top pane runs the supervisor, which has started the desk and the
signal service as background processes without windows, and the two panes below follow the logs of
these two services.

![The signal service sending MALC signals and the trading desk turning the position around on a gold chart](docs/images/signal-pipeline-demo.gif)

The signal pipeline and the grid tools both work through the same MetaTrader 5 terminal. In the
diagram below, solid lines show the default setup, and dotted lines show optional parts that are
used only when they are chosen:

```mermaid
%%{init: {"flowchart": {"curve": "linear"}}}%%
flowchart LR
    PMD["Public market data<br/>e.g. Bybit"]
    MT5["MetaTrader 5 terminal"] -- "candles" --> FS{{"Feed selection<br/>set in config"}}
    PMD -. "candles" .-> FS
    FS -- "closed candles" --> SS["Signal service<br/>Python"]
    SS -- "POST /order<br/>127.0.0.1 by default" --> TD["Trading desk<br/>Python, Flask"]
    APP["Source app"] -. "Windows notification" .-> NS["Notification service<br/>.NET"]
    NS -. "POST /order" .-> TD
    TD -- "MetaTrader5 package" --> MT5
    MT5 -- "trade history" --> AN["Analytics notebook<br/>Python, Jupyter"]
    MT5 --- TOOLS["Grid engine, simulator,<br/>panel and EAs<br/>MQL5"]
```

### Signal pipeline

A signal goes from a candle to an order in five steps:

1. The signal service reads closed candles from a market data source, which is the terminal by
   default.
2. Each strategy of the signal service looks at the latest candles and returns a direction, such as
   `BUY` or `SELL`, or no direction.
3. The signal service sends each direction to the trading desk as a small JSON message.
4. The desk checks the signal against the broker's current price and against the desk's strategy
   table, a settings file that lists each strategy allowed to trade, with that strategy's volume and
   exits. It then places or closes orders by that table.
5. When the analytics notebook is run, it reads the closed trades from the terminal and compares
   the strategies.

The optional notification service lets a desktop app that reports events only as Windows
notifications send signals to the desk. It reads the app's notifications on the same machine and
sends the ones that carry a signal to the desk as the same JSON message that the signal service
sends, so the app never connects to the desk. Why the app's signals arrive as notifications rather
than through an endpoint that the internet can reach is explained under No inbound endpoint in
[Design decisions](#design-decisions).

### Grid tools

The grid tools are not on the order path of the signal pipeline: they run inside the terminal and
place their own orders. The recording below shows `Grid_Auto` in the terminal on a demo account as
well. `Grid_Auto` is an expert advisor (a program that trades inside MetaTrader 5) that runs a grid.
In the recording, its inputs `Count` and `Gap A` are 5 and two dollars. With these inputs, it places
five buy orders below the price, two dollars apart, and new orders take the place of the ones that
fill. Each time a position opens or closes, it resets the take profit of every open position. The
take profit is the price at which a position is closed with a gain when the market reaches it.

![Grid_Auto laying a grid of buy limit orders on a gold chart and managing the positions as they fill](docs/images/grid-auto-demo.gif)

Inputs such as the gap are chosen with a simulator. On candles stored in a database, the simulator
tries every combination of the candidate values that are set when it starts, and keeps the results
in a second database. The diagram below shows how the price history in MetaTrader 5 becomes the
inputs of `Grid_Auto`, through the candle database and the simulator. The grid engine and the grid
strategy, joined by dotted lines, are code that the simulator and `Grid_Auto` share:

```mermaid
flowchart LR
    H["Price history<br/>in MetaTrader 5"] --> W["Candle_Write"] --> C[("Candles<br/>SQLite")]
    C --> S["Simulation_Grid<br/>every input combination"]
    S --> R[("Results<br/>SQLite")]
    R -- "chosen inputs" --> G["Grid_Auto<br/>on a live chart"]
    E["Grid engine and<br/>grid strategy"] -.-> S
    E -.-> G
```

[Architecture](docs/architecture.md) describes the signal pipeline and the grid tools in detail.

## Components

The table below shows what each component does and what it is built with. The name of each component
links to its own README, with its setup and details:

| Component | What it does | Built with |
|---|---|---|
| [Signal service](signal-pipeline/signal-service/README.md) | Reads closed candles and sends the signals of its strategies to the desk | Python |
| [Trading desk](signal-pipeline/trading-desk/README.md) | Checks each signal and places the order in MetaTrader 5 | Python, Flask, MetaTrader5 package |
| [Notification service](signal-pipeline/notification-service/README.md) | Sends signals from the Windows notifications of a desktop app to the desk, as an optional path | .NET 10, C# |
| [Analytics](signal-pipeline/analytics/README.md) | Reads the trade history and compares the strategies side by side | Python, pandas, Jupyter |
| [Pine scripts](pine/README.md) | Tests strategies on past data in TradingView's strategy tester, draws indicators on charts, and lints the style of the scripts | Pine Script v6, Python |
| [MetaTrader 5 tools](mt5-tools/README.md) | Holds the grid engine, the simulator, the trading panel, other expert advisors and their tests | MQL5 |
| [Scripts](scripts/README.md) | Build, test, run and supervise the system on Windows | PowerShell |

Except for grid trading, the strategies are based on trend, momentum, breakout, volume and
trading-session ideas. The signal service runs 2 of them in the pipeline. In the MetaTrader 5 tools,
`Grid_Auto`, the expert advisor in the grid tools recording, runs `Grid_Substitution`, one of 8 grid
strategies. The grid strategies are not programs of their own but code that sets the order rules of
the grid engine. The MetaTrader 5 tools also hold 18 other expert advisors. The 12 strategies of the
Pine scripts are tested on past data in TradingView's strategy tester and place no real orders. The
README of each component with strategies describes them.

<details>
<summary>Strategy names</summary>

- **Signal service:** Moving Average Line Cross (MALC), RSI Buy (RSB).
- **Pine (tested on past data):** Alpha Volume (AVS), Bullish Overnight Hold (BOH), EMA Plus RSI
  (EPR), Hull Trend (HTS), Intraday Momentum Cross (IMC), Moving Average Line Cross (MALC), Open
  Range Breakout (ORB), RSI Buy (RSB), RSI Divergence (RSD), Session Technical Rating (STR),
  Stochastic RSI (SRS), Super Trend (STS).
- **Grid strategies:** `Grid`, `Grid_Angle`, `Grid_Light`, `Grid_Linear`, `Grid_Percent`,
  `Grid_Substitution`, `Grid_Trend`, `Camarilla`.
- **Other expert advisors:** `ATR_Breakout`, `Burst`, `Grid_Dynamic`, `Grid_Manual`, `Grid_RSI`,
  `Inside_Bar_Bull`, `MA_Line_Cross`, `Supertrend_*`, `Trend_Follower`, `VWAP_*`, `Wave`.

</details>

<br>

`Trading_Panel` adds a panel to the chart for manual trading. The panel has tabs that place
breakout, grid, limit and market orders, and two more tabs that manage the pending orders and the
open positions:

<p>
  <img src="docs/images/trading-panel/grid.png" alt="Grid tab of the trading panel" width="300" height="218">
  <img src="docs/images/trading-panel/market-order.png" alt="Market tab of the trading panel" width="300" height="218">
</p>

## Design decisions

**A signal service of its own.** Because the decisions of a strategy turn into real orders,
strategies need the same tests and reviews as the rest of the code. So the signal service and its
strategies live in this repository as Python code, and tests give the strategies made-up candles and
check the directions they return. The signal service also decides only when to trade and leaves the
volume, the exits and the price check to the desk, so each side can change without the other.

**Market data sources behind one interface.** Candles come from the terminal by default, the public
market data of Bybit can take its place, and more sources may be added later. So the core of the
signal service asks for candles only through the `CandleFeed` interface and never imports the code
of a source. A new source is one more adapter that must pass the same feed tests, and a test of
every module's imports checks that the core never imports an adapter.

**Strategies as plugins.** Each strategy is a small class that keeps no state: it takes the latest
candles and returns a direction. Because a strategy keeps no state, the same inputs and the same
candles always give the same result, so a test can give a strategy made-up candles and check it
without a feed or a desk. The signal service runs the
strategies listed in its `strategies.toml`, each with a kind and inputs. The kind is the short name
of a strategy class, such as `MALC`, and the service looks it up in a fixed list of classes in its
code. So `strategies.toml` can name only the classes in that list and cannot make the service load
any other code. A new strategy is one more class in that list, as
[Strategies](signal-pipeline/signal-service/README.md#strategies) in the signal service README
describes.

**No inbound endpoint.** Signals from outside the machine would need an endpoint that the internet
can reach, with authentication, TLS, protection against forged requests, updates and monitoring.
Because the system handles real orders, it opens no endpoint that the internet can reach and takes
every signal from inside the machine. Signals from other apps arrive as Windows notifications
instead, as [No inbound endpoint](docs/security-design.md#no-inbound-endpoint) in the security
design explains.

**A simulator built for grid trading.** The inputs of a grid, such as the gap, are chosen by
comparing every combination of a few candidate values on the same stored candles. The simulator runs
all these combinations and writes the result of each one as a row of one table. It runs the same
grid engine and strategy code as live trading. The market price comes from the stored candles, and a
broker that keeps the orders and positions in memory takes the place of the real one. So the inputs
chosen in the simulator are used in live trading by the same code that the simulator ran.

**Local data stays local.** Broker candles are often covered by terms that do not allow sharing, so
the simulator keeps the candle history and the simulation results in SQLite databases outside
the repository. Account details come from git-ignored settings or environment variables, and the
password stays in the terminal.

## Building and running

The system runs on Windows 10 or 11 with a MetaTrader 5 terminal signed in to an account. The
pipeline needs Python 3.11 or newer, and the notification service and the full set of local checks
also need the .NET 10 SDK. Settings live in files copied from the examples in each component's
folder, such as `config.example.toml`, and git ignores the copies.

The everyday tasks are PowerShell [scripts](scripts/README.md), run from the repository root:

```powershell
.\scripts\Test_Pipeline.ps1                             # the same checks as CI
.\scripts\Start_Pipeline.ps1                            # run the desk and the signal service, restarting them when they stop
.\scripts\Register_Pipeline_Task.ps1                    # start the pipeline when the user signs in
.\scripts\Stop_Pipeline.ps1                             # stop the pipeline that runs in the background
.\scripts\Build_MQL5.ps1 grid-auto\Experts\Grid_Auto    # compile one MQL5 program into the terminal
```

[Operations](docs/operations.md) describes the setup, the logs and what to do when something fails.
[Using the grid tools](docs/using-grid-tools.md) walks through the grid tools, from choosing a price
range to looking after the open positions.

## Tests and CI

The tests of each component use fakes or stubs in place of the broker and the outside services, so
no test reads or changes the orders and positions of a trading account. The table below shows, for
each kind of test, what it checks and where it runs:

| Tests | What they check | Where they run |
|---|---|---|
| Python components | The behavior of the signal service, the desk, the analytics and the Pine lint, with fakes in place of MetaTrader 5 and the market data sources | CI and locally |
| Notification service | Reading signals from Windows notifications and sending them to the desk, with fakes in place of the notifications | CI and locally |
| Contracts between components | That the signal service, the notification service and the desk handle the same file of example signals, and that the desk's strategy table has every strategy that the signal service runs | CI and locally |
| PowerShell | A lint of every script, and the behavior of the supervisor and the scheduled task | CI and locally |
| MQL5 | The behavior of the grid engine, the indicators, the grid strategies and the simulator, in 32 test suites, with stubs in place of the broker | The terminal only |

The MQL5 tests are the only tests that CI does not run, because the MQL5 compiler and the MQL5 tests
run inside the terminal. CI checks only the format of the MQL5 code, and
[What runs outside CI](docs/testing.md#what-runs-outside-ci) in Testing and CI describes how to run
the MQL5 tests in the terminal.

[GitHub Actions](.github/workflows/ci.yml) runs CI on every push to `main` and on every pull
request, including the dependency updates that Dependabot proposes as pull requests once a month.
Besides the tests that the table marks for CI, CI checks the format of the Python, C#, MQL5 and
PowerShell code and the types of the Python code, and scans the git history for secrets. CI runs the
Python tests on both Python 3.11 and 3.14. It also fails when the line coverage of the application
code is below 90%, measured separately for each Python component and for the notification service.
The .NET and PowerShell jobs run on Windows. The other jobs run on Ubuntu, where the Python tests
can run because fakes stand in for the `MetaTrader5` package, which installs only on Windows.
[Testing and CI](docs/testing.md) describes how to run the same checks locally and how to fix a
failure.

The signal service and the desk are the only components that are released, each with its own tag.
Releasing is not part of CI: a tag such as `signal-service-v1.0.0` starts the
[release workflow](.github/workflows/release.yml), which checks the tag against the version in that
component's `pyproject.toml`, runs the tests again and attaches the wheel, an installable Python
package, to a GitHub release. The release workflow is the only workflow with write access to the
repository.

## Constraints

- Windows only: the `MetaTrader5` package needs a MetaTrader 5 terminal on Windows, and the
  notification service reads Windows notifications.
- The pipeline needs the terminal running and signed in within the user's session.
- A market data source other than the terminal may not be available in every country, and its terms
  decide whether its data may be used for automated trading.
- The security design covers only the default setup, in which the whole system runs on one personal
  machine and the desk accepts requests only from that machine. In that setup, the system trusts the
  programs of the signed-in user, as
  [Assumptions](docs/security-design.md#assumptions) in the security design explains.

## Acknowledgements

The whole system is built on MetaTrader 5 and the MQL5 language from MetaQuotes. The Pine scripts
are written for TradingView, and the signal service can read the public market data of Bybit. The
code also uses Flask, Waitress, pandas, Jupyter, .NET and Microsoft.Extensions, and its checks use
pytest, coverage.py, ruff, mypy, xUnit, coverlet, clang-format, PSScriptAnalyzer, Pester,
gitleaks and GitHub Actions. The author is grateful to the people who build and maintain them.

## About this repository

Before publication, secrets, account details and broker data were removed from the private project.
Third-party code, such as MQL5 standard library files and community scripts, was left out. The git
history starts from that clean-up, so it does not show the earlier development.

MetaTrader and MQL5 are registered trademarks of MetaQuotes Ltd. TradingView and Bybit are
trademarks of their respective owners. This project is not affiliated with, endorsed by or sponsored
by MetaQuotes, TradingView, Bybit or any broker.

## License

[MIT](LICENSE)
