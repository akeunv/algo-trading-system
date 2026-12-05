# MetaTrader 5 tools

The MetaTrader 5 tools are MQL5 programs that run inside the MetaTrader 5 terminal. Most of the
programs serve grid trading: an engine that places and updates a grid of orders, the `Grid_Auto`
expert advisor that runs the engine, a simulator to tune the inputs of the grid and a panel for
manual orders. An expert advisor is a program that the terminal runs on a chart, and that can place
orders. The folder also holds other strategy expert advisors and the tests of the engine.
[Using the grid tools](../docs/using-grid-tools.md) shows the order in which the grid tools are
used.

These programs are separate from the signal pipeline, the other part of the system, which the
[Algo Trading System](../README.md) README describes. Each expert advisor decides on its own
orders and places them in the terminal. None of the programs sends signals to the
[trading desk](../signal-pipeline/trading-desk/README.md) or receives signals from it.

Each folder below holds one part of the tools, and keeps the folders of the terminal's `MQL5`
folder (`Experts`, `Include`, `Scripts`, `Services`) inside it:

| Folder | What it holds |
|---|---|
| [`grid-auto`](grid-auto) | The grid engine, the grid strategies built on it, the `Grid_Auto` expert advisor and the grid scripts |
| [`grid-simulator`](grid-simulator) | Services that store candles and replay them through the engine |
| [`trading-panel`](trading-panel) | A panel on the chart for manual orders, and an expert advisor that moves stops to break-even |
| [`strategies`](strategies) | Other expert advisors, each trading one strategy |
| [`tests`](tests) | A test framework and the tests of the engine and its modules |
| [`shared`](shared) | Code used by several of the folders above: arrays, formatting, indicators and trading helpers |
| [`presets`](presets) | An example input set for the `VWAP_Target_Bull` expert advisor |

## The grid engine

The grid engine in `grid-auto/Include/Engine` runs the same eight steps in a fixed order. One pass
through the eight steps is called a round. A `Model` struct holds all the state of a round: the
market price, the account and the settings of the grid. It also holds two tables of functions.
The first table holds the function that the round calls for each step, and a grid strategy puts
its own functions into some of the steps. The second table, called `api`, holds the functions
that reach the broker and the functions that read the price history of a symbol: past candles,
the average true range and the exponential moving average. `api` also holds the reference time of
the history reads. A history read returns the values as they were at the reference time, and a
reference time of 0 stands for the current time. `Task_Runner` calls the steps in this order:

```
indicate → calculate → produce → validate → map → send → update → print
```

1. **indicate** reads the indicators that the grid strategy needs from the price history.
   `Grid_Angle` and `Grid_Linear` read the 20-day average true range and the previous daily
   candle. `Grid_Trend` works out two trend checks: one from the last three candles and the
   14-period average true range, and one from the 21-, 50- and 200-period exponential moving
   averages. The other grid strategies have no indicate step.
2. **calculate** works out the values that all the orders of the round share, such as the time at
   which the orders expire.
3. **produce** lists the orders that the grid should have at the current price.
4. **validate** checks each order in the list. The validate step reads the market price once for
   all the orders, and it returns `FAIL` without checking the orders when the market price is not
   above 0.
   The checks include whether an order or a position with the same name already exists, whether
   the open price is inside the price limits, whether the open price is below the market price for
   a buy and above the market price for a sell, and whether the volume is inside its limits. The
   grid strategy decides which checks an order must pass. `Grid_Trend` also requires both trend
   checks of its indicate step to pass.
5. **map** turns each order that passed into a trade request.
6. **send** sends the trade requests.
7. **update** works out new take profits for the open positions and sends them.
8. **print** prints the orders, the results of their checks and the replies to the requests.

`Task_Runner` records the result of each step in the model. When the model has no function for
a step, `Task_Runner` does not call the step and records `UNDEFINED`. When a step returns `FAIL`,
`Task_Runner` skips part of the rest of the round and records each skipped step as `SKIPPED`:

- When indicate or calculate returns `FAIL`, `Task_Runner` skips every later step but print.
- When produce, validate, map or send returns `FAIL`, `Task_Runner` skips the later steps among
  these four. `Task_Runner` still runs the update step, which can set new take profits for the
  open positions.

`Task_Runner` writes one line to the Experts log when the first step that returns `FAIL` in a
round differs from that of the round before, such as
`Round failed at produce, skipped validate, map, send`. `Task_Runner` writes another line when a
round runs without a `FAIL` after a round with one.

An order that fails its checks does not make the validate step return `FAIL`. The map step turns
only the orders that passed their checks into trade requests, so an order that fails its checks
reaches no broker.

Each order is named after the prefix of the grid and its open price. The prefix is a setting of
the grid, `G` by default, so an order at 4500 is named `G 4500.000`. The validate step rejects an
order whose name is already used by an order or a position, so the same order is not placed
twice.

The steps reach the broker and the price history only through the functions in `api`. The simulator
puts its own broker functions into `api`. The tests put in stubs for the broker. The tests also put
in stubs for the price history, except the indicator tests and the tests of the history reads, which
read the terminal's price history. The same strategy code therefore runs against the terminal, the
simulator and the tests. [The MetaTrader 5 tools](../docs/architecture.md#the-metatrader-5-tools) in
Architecture describes this design.

`Grid_Auto` is the expert advisor that runs the engine in the terminal. Every second by default,
`Grid_Auto` reads the ask price of the chart's symbol and runs one round with the
`Grid_Substitution` strategy. [Grid_Auto](../docs/using-grid-tools.md#grid_auto) in Using the grid
tools describes what one round of `Grid_Auto` does and the inputs that it reads.

The grid strategies are in `grid-auto/Include/Grid_Strategy`: `Grid`, `Grid_Angle`, `Grid_Light`,
`Grid_Linear`, `Grid_Percent`, `Grid_Substitution`, `Grid_Trend` and `Camarilla`. Each strategy
has a `configure` function, which sets the indicate, calculate, produce and update steps in the
first table, together with the strategy's rule for which checks an order must pass. `configure`
sets no indicate step for the strategies other than `Grid_Angle`, `Grid_Linear` and `Grid_Trend`.
`configure` of `Grid_Linear`, `Grid_Percent`, `Grid_Substitution` and `Grid_Trend` sets the
strategy's own update step, and `configure` of the other grid strategies sets the shared update
step of the engine. The engine's `Initializer` puts the default settings, the terminal functions
of `api` and the shared validate, map, send and print steps into the model, and then calls
`configure` of `Grid`. `Grid_Auto`, the `Camarilla` script and `Simulation_Grid` call
`Initializer` and then `configure` of the strategy that they run. That second `configure` sets
all four steps and the rule for the checks again, so none of the choices of `configure` of `Grid`
remain.

`Accumulation` and `Ride` are two more strategies on the same engine, each in a folder of its
own. `Accumulation` sizes a grid from a budget with one of three methods. `Ride` lays a grid from
the low to the close of the previous candle, a daily candle by default. The code in `TPO` builds
a time-price-opportunity profile, which shows how often the price has visited each level. The
code in `Grid_Range` and `Grid_Sizing` works out the range and the size of a grid. The scripts in
`grid-auto/Scripts` run these calculations, one round of a grid, or a change to the take profits
of the open positions. [Using the grid tools](../docs/using-grid-tools.md) describes each script.

## The simulator

The simulator replays stored candles through the grid engine and tries many combinations of the
grid's inputs on the same candles. The strategy tester of MetaTrader 5 is a general tool for
testing and optimising expert advisors. The grid work called for something narrower: every
combination of a few inputs, tried on the same stored candles and written to one table for
comparison.

The simulator runs as MetaTrader services rather than scripts. A service runs in the background
without being attached to a chart, and a simulation runs longer as the period and the input
ranges grow. The simulator works in two stages:

1. **Store the candles.** `Candle_Write` reads the candles of a symbol and a period from the price
   history in the terminal. By default these are the one-minute candles of `XAUUSD` in
   December 2025. It writes them to a table of a local SQLite database through the
   database functions of MQL5, the table `XAU` in `cnd.sqlite` by default. When `Candle_Write`
   runs again into the same table, it skips each candle whose time is already in the table.
   `Candle_Read` prints the candles of one month from the table, December 2025 by default, for
   checking.
2. **Replay them.** `Simulation_Grid` reads the stored candles of each month from the month of
   the begin date in its inputs to the month of the end date, December 2025 for both by default.
   It then simulates every combination of three inputs: `Gap A` (the gap between entries),
   `Gap D` (the gap between exits) and `Exit Distance` (the distance from an entry to its exit).
   Each input is given as a range in the form `from:to:step`. Each combination starts with no
   orders and no positions, and runs through the candles in time order.

The other inputs of `Simulation_Grid` stay the same for every combination:

| Input | Default | What it sets |
|---|---|---|
| `Strategy` | `GRID_SUBSTITUTION` | The grid strategy, `Grid_Substitution` by default, which is also the strategy of `Grid_Auto` |
| `Count` | `20` | The number of orders that the produce step lists in each round |
| `Volume` | `0.01` | The volume of each order in lots. An order outside 0.01 to 0.2 lots fails the validate step |
| `Update Mode` | `UPDATE_UE` | Which change in the number of open positions makes the update step set their take profits again: any change (`UPDATE_UE`), a rise (`UPDATE_IC`), a fall (`UPDATE_DC`) or none (`UPDATE_NO`). `Grid_Linear` and `Grid_Substitution` have their own update steps, which do not read this input, so the input has no effect with these two strategies. `Grid_Substitution` is the default strategy |
| `Price Min (0 = off)` | `0` | The lowest open price of an order. Only `Grid` and `Grid_Substitution` check it |
| `Price Max (0 = off)` | `0` | The highest open price of an order. Only `Grid` checks it, so the input has no effect with the default strategy |
| `Pause per Candle (ms)` | `1` | A pause after each candle |

For each candle, `Simulation_Grid` takes the following steps:

1. It sets the market price to the open of the candle and the reference time of `api` to the time
   of the candle, and runs one round of the engine.
2. `Simulated_Broker` takes the place of the terminal's broker functions in `api` and keeps the
   orders and positions in memory. The orders are buy limit orders. An order becomes a position when
   the low of the candle reaches the open price of the order.
3. A position closes at its take profit when the high of the candle reaches the take profit, and
   the gain is added to the combination's `balance`. The positions have no stop loss, so a
   position closes only at its take profit. A position that opened on a candle can close on the
   same candle.
4. The positions still open are valued at the close of the candle, as the combination's
   unrealized result.

The simulator fills the orders and closes the positions from the open, high, low and close of each
candle only. It does not model the spread, slippage, or the order in which the prices inside a
candle came.

In the simulator, the price history still comes from the terminal. With `GRID_ANGLE` and
`GRID_LINEAR`, the indicate
step of each round reads the 20 daily candles before the day of the candle from the terminal's
history. When the terminal does not have those 20 daily candles, the indicate step returns
`FAIL`, and the round places no order and sets no take profit.

At the end of the candles, each combination is written as one row of the result table, which is
`Simulation` in `gs.sqlite` by default.
[Simulation_Grid](../docs/using-grid-tools.md#simulation_grid) in Using the grid tools describes the
columns.

`Simulation_Accumulation` and `Simulation_Ride` are services in the same folder as
`Simulation_Grid`, but they do not replay candles. Each service is a dry run of the strategy in
its name. It calculates the grid once from the current prices of the symbol in its `Symbol`
input and prints the result to the Experts log without sending any order. A service is not
attached to a chart, so the input has no default, and the service stops with a message when it
is empty.

The candle and result databases stay in the terminal's `MQL5\Files` folder, outside the
repository. The candle database holds candles from the broker's price history, and the broker's
terms may not allow the candles to be shared.

## The trading panel

`Trading_Panel` is an expert advisor that adds a panel for manual orders to the chart. A row of
buttons switches between six tabs. [`docs/images/trading-panel`](../docs/images/trading-panel)
has a screenshot of each tab, and the table below lists what each tab does:

| Tab | What it does |
|---|---|
| **B**reakout | Places a breakout order |
| **G**rid | Calculates a grid and places it as buy or sell orders |
| **L**imit | Places buy or sell limit orders |
| **M**arket | Buys or sells at the market price, and shows market information |
| **O**rders | Deletes orders, or moves their take profits and stops |
| **P**ositions | Closes positions |

<p>
  <img src="../docs/images/trading-panel/grid.png" alt="Grid tab of the trading panel" width="300" height="218">
  <img src="../docs/images/trading-panel/market-order.png" alt="Market tab of the trading panel" width="300" height="218">
</p>

`BOH_Position_Manager` is a separate expert advisor that looks after the positions of one
strategy: the positions whose comment begins with `BOH` by default. Every second by default, it
moves the stop loss of each of these positions to the open price once the price has covered a
share of the distance from the open price to the take profit. The share is `Trigger Ratio`, 0.5
(half the distance) by default. For a buy position at 4500 with a take profit at 4600, the stop
loss moves to 4500 when the bid reaches 4550. For a sell position at 4500 with a take profit at
4400, the stop loss moves to 4500 when the ask falls to 4450. A position without a take profit is
left as it is, and so is a position whose stop loss is already at the open price or on the profit
side of it. `BOH_Position_Manager` can also close all the positions of the strategy named in its
`Strategy (empty = off)` input at a set time of day, 23:50 in the trade server's time by default.
That input is empty by default, so the closing at a set time is off.

## Strategy expert advisors

The expert advisors in `strategies/Experts` each trade one strategy, with inputs of their own
such as the volume, the risk and the timeframe. Most of them run on a timer, every second or
every few seconds by default. Two of them work differently. `Grid_Manual` places a fixed grid
between two prices once, when it is attached to a chart. `Supertrend_Pro` runs on every new price
of the chart's symbol. Except for `Grid_Manual`, each expert advisor gives its orders a comment
that begins with a short code of its strategy, such as `AB` for a buy of `ATR_Breakout`. With
these comments, a person or a program such as `BOH_Position_Manager` can tell the positions of
each strategy apart in the terminal.

The expert advisors fall into these groups:

- **Grid:** `Grid_Dynamic`, `Grid_Manual` and `Grid_RSI`
- **Trend:** `Supertrend_Bull`, `Supertrend_Bear`, `Supertrend_Pro` and `Trend_Follower`
- **VWAP:** `VWAP_Reversion`, `VWAP_Target` and `VWAP_Trend_Ride`, each in a bull and a bear
  version
- **Breakout and momentum:** `ATR_Breakout`, `Burst`, `Inside_Bar_Bull` and `Wave`
- **Moving averages:** `MA_Line_Cross`

## Tests

The tests run on a test framework written for this project, in `tests/Include/Test`. Each test
class lists its test functions, runs them and prints how many passed. The `Run_Tests` script runs
all thirty-two test classes and prints the result of each class and the total to the Experts
log of the terminal.

The tests cover these parts of the tools:

- **The engine:** the task runner and the steps that it skips after a failed step, the validator,
  the position filter and updater, the mapping to trade requests, the update of positions through
  `api`, the reads of the price history from the terminal at a reference time, and the expiry time
  of orders.
- **The indicators:** the average true range, the moving average, the Bollinger bands, the
  candle reader and the indicate step.
- **The grid strategies and calculations:** `Grid`, `Grid_Angle`, `Grid_Trend`, `Camarilla`,
  `Grid_Range` and `Grid_Sizing`, and the steps that the `configure` function of each grid
  strategy puts into the model.
- **The other modules:** the `Accumulation` and `Ride` strategies and the `TPO` profile.
- **The simulator:** the fills and closes on a candle, the unrealized result, the counts of
  positions, the reference time of each round, the candle table, which keeps one candle for each
  time, and the result table.
- **The break-even rule** of `BOH_Position_Manager`, and the array helpers.

When a test needs the broker, it fills `api` with stubs that return fixed data, such as `Null_API`
or `Position_Stub`, so the tests do not read or change the orders and positions of the account.
The indicator tests and the tests of the history reads read the daily price history of the
chart's symbol and work out the expected values from it. The indicator tests and the tests of the
history reads pass on any symbol whose daily history goes back to December 2025.

To run the tests, build `tests\Scripts\Run_Tests` as described under [Building](#building), and
run the `Run_Tests` script on a chart in the terminal.

## Building

[`Build_MQL5.ps1`](../scripts/Build_MQL5.ps1) builds one MQL5 program from the folders of
`mt5-tools`. MetaEditor, the editor and compiler that comes with the terminal, looks up
`#include <...>` in one include folder, so the script first gathers the include folders in one
place. It takes these steps:

1. It copies the MQL5 standard library of the terminal and the `Include` folder of each folder
   in `mt5-tools` to a temporary folder.
2. It compiles one entry file there and waits until MetaEditor has finished.
3. It prints the errors from the compiler log.
4. When MetaEditor wrote no compiled program, the script stops with exit code 1 and copies
   nothing.
5. Otherwise, it copies the compiled program into the terminal's folder of the same kind as the
   entry file's folder, such as `MQL5\Experts` for a file in `grid-auto\Experts`.

The script reads the path of MetaEditor from `MT5_METAEDITOR_PATH` and the data folder of the
terminal from `MT5_TERMINAL_DATA_PATH`, unless the paths are given as parameters. The entry file
is given relative to `mt5-tools`, without its extension. These commands run from the repository
root:

```powershell
$env:MT5_METAEDITOR_PATH    = "C:\Program Files\<terminal>\MetaEditor64.exe"
$env:MT5_TERMINAL_DATA_PATH = "<terminal data folder>"

.\scripts\Build_MQL5.ps1 grid-auto\Experts\Grid_Auto
.\scripts\Build_MQL5.ps1 tests\Scripts\Run_Tests
```

[`Build_MQL5_Secondary.ps1`](../scripts/Build_MQL5_Secondary.ps1) builds in the same way for a
second terminal, whose data folder it reads from `MT5_SECONDARY_TERMINAL_DATA_PATH`.

The builds and the test runs happen on the local machine rather than in CI. The compiler comes with
the MetaTrader 5 terminal, and the tests run inside a running terminal.
[What runs outside CI](../docs/testing.md#what-runs-outside-ci) in Testing and CI describes what CI
checks instead.

## Formatting

The MQL5 sources follow the LLVM style of clang-format, which is set in
[`.clang-format`](.clang-format). clang-format reads MQL5 as C++, because the two languages share
most of their syntax. The exception is the date and colour literals of MQL5, such as
`D'2026.11.18 15:30'`. clang-format splits such a literal into `D '2026.11.18 15:30'`, which MQL5
does not read as a literal.

[`format.ps1`](format.ps1) formats every source file under the current folder, so it is run from
this folder. It takes three steps for each file:

1. If the file is saved as UTF-16 LE with a byte order mark, it converts the file to UTF-8
   without a byte order mark.
2. It puts each line with a date or colour literal between `// clang-format off` and
   `// clang-format on`, so clang-format leaves the line as it is.
3. It runs clang-format on the file in place.

```powershell
cd mt5-tools
.\format.ps1
```

CI runs `clang-format --dry-run --Werror` over the MQL5 sources, and so does
[`Test_Pipeline.ps1`](../scripts/Test_Pipeline.ps1) on the local machine. The check reports an
error when a file is not formatted, and it changes no file. A file is therefore formatted with
`format.ps1` before it is committed.
