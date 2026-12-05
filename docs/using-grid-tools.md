# Using the grid tools

English | [한국어](using-grid-tools.ko.md)

This guide describes the grid tools in [`mt5-tools`](../mt5-tools/README.md) in the order in which
they are used: choosing a price range, working out the cost, tuning the inputs on stored candles,
running the grid, and looking after the open positions. For each tool, it gives the inputs, the
lines that the tool writes, and whether the tool sends orders or changes take profits.

The guide does not recommend a range, an input value or a strategy. The tools calculate and compare
the values that the user enters, and the choice among the results stays with the user.

## How the grid works

The grid that these tools work with only buys. It places buy limit orders at a fixed gap below the
current price, and a buy limit order opens a buy position when the price falls to the price of the
order. A position usually has a take profit, the price at which the position closes with a gain;
step 4 describes the cases in which a position has none. The positions have no stop loss, so while
the price keeps falling, the open positions stay open and their loss grows.
[2. Work out the cost](#2-work-out-the-cost) works out how large that loss is when the price falls
through the whole range in which the grid places orders. The current profit or loss of each open
position is shown in the Trade tab of the MetaTrader 5 terminal; the tools in this guide do not
write it.

Each order is named after a prefix and its open price. The orders of the grid start with `G`, as in
`G 4350.000`, and the orders of `Camarilla` in step 4 start with `CW` or `CD`. Before a tool places
an order, it checks whether an order or a position with the same name already exists, and if one
does, it places no order at that price. So each price holds at most one order or position of the
grid. When the position at a price closes at its take profit, the name disappears, and `Grid_Auto`,
the expert advisor that keeps the grid running, can place a buy order at that price again in its
next round. In this way, the grid can buy at the same price and sell at the take profit again and
again while the price moves up and down. A round is one pass that `Grid_Auto` runs each time its
timer fires.

The tools are MetaTrader 5 programs of three kinds, and all of them write their output to the
Experts tab of the terminal:

- A script, such as `Grid_Range_Calculation`, runs once when it is attached to a chart and then
  ends.
- The expert advisor `Grid_Auto` runs a round on a timer for as long as it is attached to its chart.
- The services `Candle_Write` and `Simulation_Grid` run without a chart.

In the inputs, prices, gaps and distances are in the price units of the chart's symbol, and volumes
are in lots. The prices and distances in the output of the tools use the same units.

The table below shows the tools of each step, and whether each tool sends orders or changes the take
profits of open positions:

| Step | Tool | Sends orders or changes take profits |
|---|---|---|
| 1. Choose the range | `TPO_Calculation`, `ATR_Period_Scan` | No |
| 2. Work out the cost | `Grid_Range_Calculation`, `Profit_Calculation`, `Accumulation_Calculation` | No |
| 3. Tune the inputs | `Candle_Write`, `Simulation_Grid` | No |
| 4. Run the grid | `Grid_Auto`, `Grid`, `Camarilla` | **Yes** |
| 5. Look after the open positions | `Position_Calculation`, `Position_Update_Manual` | No |
| 5. Look after the open positions | `Position_Update_Grid`, `Enforce_Min_Profit` | **Yes** |

## 1. Choose the range

The two scripts of this step show how the price of the chart's symbol has moved in the past.
`TPO_Calculation` counts on how many days the price passed through each price level, and
`ATR_Period_Scan` works out the average height of the daily, weekly and monthly candles.

### TPO_Calculation

`TPO_Calculation` counts, for each price level, the days on which the price passed through that
level. The script reads the daily candles of the chart's symbol from `Start Date` to yesterday. It
reads daily candles whether the chart shows one-minute or one-hour candles, so the result does not
depend on the chart. The levels start at the highest high of the period, rounded down to a multiple
of `Level Gap`, and go down in steps of `Level Gap`. The price passed through a level on a day when
the level lies between the low and the high of that day.

The script writes one line for each level, from the highest level down. Each line gives the level,
the number of days in brackets, and one `+` for each day. Three of the lines end with `POC`, `VAH`
or `VAL`, and a last line gives the statistics of the period. For example, if `Start Date`,
`Level Gap` and `Average Multiplier` are the defaults `2025-10-06`, `10` and `1`, and the script
runs on an `XAUUSD` chart on 4 December 2026, the three marked lines and the last line are:

```text
5170 (16): ++++++++++++++++                         VAH
4100 (46): ++++++++++++++++++++++++++++++++++++++++++++++ POC
3950 (17): +++++++++++++++++                        VAL
AVG: 15.94 | AVM: 1.00 | POC: 4,100 | VAH: 5,170 | VAL: 3,950 | VAD: 1,220 | RAH: 5,598 | RAL: 3,427 | RAD: 2,171
```

The marks and the statistics mean the following. `POC` is the level with the most days. `AVG` is the
average number of days of a level multiplied by `Average Multiplier`, and `AVM` is the value of
`Average Multiplier`. `VAH` and `VAL` are the highest and the lowest of the levels with at least
`AVG` days, and `VAD` is the distance between them. So raising `Average Multiplier` raises `AVG`,
and `VAH` and `VAL` move closer together. This rule differs from the value area of 70 percent that
market profile charts often use. `RAH`, `RAL` and `RAD` are the highest high, the lowest low and the
distance between them over the period.

### ATR_Period_Scan

`ATR_Period_Scan` works out the average height of the candles of the chart's symbol for each period
from `1` to `Max Period`. The height of a candle is its high minus its low, and for a period of `n`,
the script averages the heights of the last `n` finished candles. It does this for the daily, weekly
and monthly candles in turn, so the default `Max Period` of `100` gives 300 lines. For example, if
`Max Period` is the default `100` and the script runs on an `XAUUSD` chart on 4 December 2026, the
first three lines are:

```text
 PERIOD_D1 | Period: 001 | ATR: 140.33
 PERIOD_D1 | Period: 002 | ATR: 124.70
 PERIOD_D1 | Period: 003 | ATR: 113.17
```

Each line gives the kind of candle (`PERIOD_D1` for daily, `PERIOD_W1` for weekly and `PERIOD_MN1`
for monthly candles), the period, and the average height (`ATR`) in the price units of the symbol.

## 2. Work out the cost

The scripts of this step work out how large a loss the open positions hold if the price falls
through the whole range of the grid. This guide calls that loss the cost: the loss of the open
positions when every order of the range has opened and the price has fallen to the lowest order.
Each position then loses the distance from its entry down to the lowest order, times its volume.
Counting the lowest order as `0`, the order `i` steps above it loses `i × gap × volume`, and the
cost is the sum of these losses.

The orders start at `Range High` and lie one gap apart, down to the last one that is not below
`Range Low`, so the lowest order can lie a little above `Range Low`. In a range from `4000` to
`3400` at a gap of `9`, for example, the lowest order is 66 gaps below `4000`, at
`4000 − 66 × 9 = 3406`, because the next order, at `3397`, would be below `3400`. If the price falls
below the lowest order, the loss keeps growing: for each price unit of the fall, it grows by the
total volume of the open positions.

The cost is in price units times lots. To convert the cost to an amount of money, multiply it by the
contract size of the symbol, the amount of the symbol in one lot. The amount is in the profit
currency of the symbol. The symbol's specification in MetaTrader 5 shows the contract size and the
profit currency, and both differ between symbols and brokers. For example, if the contract size is
`100`, a cost of `200` is a loss of 20,000 in the profit currency.

### Grid_Range_Calculation

`Grid_Range_Calculation` shows how the cost of one range changes with the gap between the orders.
`Range High` and `Range Low` set the range, and `Volume` sets the volume of each order. The script
starts at the gap `Gap From` and lowers it by `Gap Step` until it reaches `Gap To`, so `Gap From`
must not be smaller than `Gap To`. If it is smaller, the script writes no line, and if the two are
equal, the script writes one line. The script uses only these inputs, so it writes the same lines on
any chart and on any day.

The script writes one line for each gap. For example, if the inputs are the defaults, a range from
`4000` to `3400`, gaps from `10` down to `3` in steps of `1`, and a volume of `0.01`, the script
writes eight lines, and the lines for the gaps `9` and `3` are:

```text
Gap:      9.0 | Count:       67 | Cost:       198.99   | Distance: 600.00     | RAH:      4,000.00   | RAL:      3,400.00   | Volume:   0.01
Gap:      3.0 | Count:      201 | Cost:       603.00   | Distance: 600.00     | RAH:      4,000.00   | RAL:      3,400.00   | Volume:   0.01
```

`Count` is the number of orders that fit between `Range High` and `Range Low` at that gap, both ends
included: the whole part of the height of the range divided by the gap, plus one. `Cost` is the cost
of those orders, the sum of the losses described at the start of this step. In the line for the gap
of `9`, for example, `Count` is 67 because the whole part of `600 ÷ 9 = 66.7` is 66. `Cost` is
`198.99` because each order above the lowest one loses `9 × 0.01 = 0.09` more than the order below
it, so the cost is `0.09 × (0 + 1 + … + 66) = 198.99`. The other columns repeat the inputs:
`Distance` is the height of the range, `RAH` and `RAL` are its high and low, and `Volume` is the
volume of each order.

In the two lines above, the gap of `3` is a third of the gap of `9`, and it holds three times as
many orders, 201 against 67, at about three times the cost, `603.00` against `198.99`. So a smaller
gap buys more often as the price falls, and holds a larger loss when the price reaches the lowest
order.

If `Gap Step` is `0` or less, the script writes `Gap Step must be greater than zero` and stops.

### Profit_Calculation

`Profit_Calculation` works out, for each entry of a range, the gain of the position if it closes at
its take profit, and adds the gains up. The script places entries from `Range High` down to
`Range Low`, `Gap A` apart, each with a volume of `Volume`. Like `Grid_Range_Calculation`, the
script uses only its inputs, so it writes the same lines on any chart and on any day. The top entry
gets a take profit of `Range High` plus `Gap D`, and each entry below gets a take profit `Gap D`
higher than the take profit of the entry above it. So the lower an entry is, the higher its take
profit, and the farther the price has to rise again before that position closes.

The take profits that `Grid_Auto` gives its open positions also rise by `Gap D` from one entry to
the next lower one, but they start at the lowest take profit that its open positions already have,
not at `Range High` plus `Gap D`. [Grid_Auto](#grid_auto) in step 4 describes them.

The script writes one line for each entry in the form `number | take profit - entry = gain`, where
the gain is the take profit minus the entry, times `Volume`. A last line, `Sum`, gives the total of
the gains, which are in price units times lots, like the cost. For example, if the inputs are the
defaults, a range from `4000` to `3400`, a `Gap A` of `10`, a `Gap D` of `20` and a volume of
`0.01`, the script writes 61 entry lines, one for every `10` from `4000` down to `3400`, and the
first two, the last one and the sum are:

```text
1 | 4020.0 - 4000.0 = 0.2
2 | 4040.0 - 3990.0 = 0.5
61 | 5220.0 - 3400.0 = 18.2
Sum: 561.2
```

`Sum`, `561.2` in price units times lots, is the total of the gains of the 61 entry lines, worked
out as if each position closed once at its take profit. The lower a position is, the farther the
price has to rise before the position closes. The take profit starts at `4020` for the top entry and
rises by `20` for each entry below, so the lowest entry, `3400`, which is 60 entries below the top,
has a take profit of `4020 + 60 × 20 = 5220`, as the last entry line shows. That position closes
only when the price rises again from `3400` to `5220`.

If `Gap A` is `0` or less, the script writes `Gap A must be greater than zero` and stops.

### Accumulation_Calculation

`Accumulation_Calculation` works out a grid for the `Accumulation` strategy in three ways, `CDDG`,
`CDDR` and `FIXED`, and writes one line for each, so that their order counts and costs can be
compared. The range runs from the middle line down to the lower line of the Bollinger Bands of the
chart's symbol, calculated on daily candles over 20 days at 2 standard deviations. So unlike the
other two scripts of this step, the script writes different lines on different symbols and on
different days. For the top of the range, the script rounds the middle line down to a whole price
and then down to a multiple of `Accumulation Gap`. For the bottom, it rounds the lower line down to
a whole price. Because of this rounding, the `High` and `Low` that the script writes can differ a
little from the band values on the chart. All three ways start from `Accumulation Gap` and
`Accumulation Volume`, and `CDDG` and `CDDR` also use `Budget`, the largest cost to allow:

- `CDDG` keeps the range and narrows the gap. It starts at `Accumulation Gap` and lowers the gap by
  `0.1` at a time. A smaller gap holds more orders and costs more, so `CDDG` stops at the smallest
  gap whose cost is still within `Budget`.
- `CDDR` keeps the gap and the top of the range, and keeps only as many orders from the top as
  `Budget` allows, so the bottom of the range rises.
- `FIXED` keeps the range and the gap as they are, whatever `Budget` is.

[The grid engine](../mt5-tools/README.md#the-grid-engine) in the MetaTrader 5 tools README describes
the `Accumulation` strategy.

Each line gives the way, the result (`SUCCESS` or `FAIL`), the `High` and `Low` of the range, the
`Gap`, the `Count` of orders and the `Cost`. For example, if `Budget`, `Accumulation Gap` and
`Accumulation Volume` are the defaults `300`, `1` and `0.01`, and the script runs on an `XAUUSD`
chart on 4 December 2026, the lines are:

```text
CDDG  | SUCCESS   | High:  3743.00 | Low:  3406.00 | Gap:   1.0 | Count: 338 | Cost:   569.53
CDDR  | SUCCESS   | High:  3743.00 | Low:  3499.00 | Gap:   1.0 | Count: 245 | Cost:   298.90
FIXED | SUCCESS   | High:  3743.00 | Low:  3406.00 | Gap:   1.0 | Count: 338 | Cost:   569.53
```

In these lines, only `CDDR` stays within the budget: it keeps the gap of `1` and only the top 245
orders, because a 246th order would raise the cost to `301.35`, over the `Budget` of `300`. So the
bottom of the range rises to `3499`, and the cost is `298.90`. `CDDG` writes the same values as
`FIXED` for this reason. `CDDG` starts at the gap of `1`, where the cost is already `569.53`, over
the `Budget` of `300`. A smaller gap would cost even more, so `CDDG` keeps the gap of `1` and the
whole range, which is what `FIXED` does, and writes the cost over the budget. So `SUCCESS` means
only that the calculation finished, not that the cost is within `Budget`. To see whether a line is
within the budget, compare its `Cost` with `Budget`.

When the script cannot read the Bollinger Bands, the result is `FAIL`. In that case, check that the
terminal has the daily price history of the chart's symbol.

## 3. Tune the inputs

The simulator replays past prices for many combinations of the inputs of `Grid_Auto`, so that the
combinations can be compared on the same prices without sending any order. `Candle_Write` stores the
candles of the past prices, and `Simulation_Grid` replays them. Both are services, and
[The simulator](../mt5-tools/README.md#the-simulator) in the MetaTrader 5 tools README describes how
to start them, their inputs, and how a candle is replayed.

### Candle_Write

`Candle_Write` reads the candles of a symbol and a period from the price history of the terminal and
writes them to a table of a local SQLite database. `Simulation_Grid` reads candles only from this
table, so the candles of the whole period to replay have to be stored first. With the defaults, both
services use the same dates, December 2025, and the same table, `XAU` in `cnd.sqlite`. So to replay
other dates or to use another table, change the inputs of both services together.

### Simulation_Grid

`Simulation_Grid` replays the stored candles once for each combination of three inputs of
`Grid_Auto`: `Gap A`, the gap between entries, `Gap D`, the gap between take profits, and
`Exit Distance`, the distance from the first entry to its take profit. Each of the three takes a
range of values in the form `from:to:step`. `:to` and `:step` can be left out: without `to`, the
range holds only `from`, and without `step`, the step is `1`. For example, the defaults of
`Simulation_Grid` are `6` for `Gap A`, `1:10` for `Gap D` and `10:200` for `Exit Distance`, which
give 1, 10 and 191 values, so the service replays the candles for 1,910 combinations. Each
combination starts with no orders and no positions, and the replay follows the strategy that the
`Strategy` input names, by default `Grid_Substitution`, the strategy that `Grid_Auto` runs.

At the end of the candles, `Simulation_Grid` writes each combination as one row of the result table,
`Simulation` in `gs.sqlite` by default. The table below shows the columns of a row:

| Column | Value |
|---|---|
| `id` | The number of the row |
| `begin`, `end` | The `Begin` and `End` inputs, the period to replay |
| `gap_a`, `gap_d`, `exit_distance` | The combination of inputs |
| `balance` | The total gain of the positions that closed |
| `unrealized` | The result of the positions still open, valued at the close of the last candle |
| `unrealized_low` | The lowest value of `unrealized` at the close of any candle, `0` or less |
| `pos_t` | The number of positions still open at the end |
| `pos_w` | The number of those positions that are not at a loss at the close of the last candle, that is, whose entry is at or below that close |

The values of `balance`, `unrealized` and `unrealized_low` are in price units times lots, like the
cost in step 2. `unrealized_low` is `0` or less, so a lower value means that the open positions held
a deeper loss at some candle of the replay. `unrealized_low` differs from the cost: the cost assumes
that the price falls to the lowest order of the range, while `unrealized_low` is the largest loss
that the open positions held during the replay, measured at the close of each candle.

`Simulation_Grid` stops with a message in two cases. If a range input is not in the form
`from[:to[:step]]`, or its `to` is smaller than its `from`, or its `step` is `0` or less, the
service writes `Invalid parameter range; use from[:to[:step]]`; check the three range inputs. If
reading the stored candles of a month fails, the service writes `Failed to read candles for` with
the month, such as `2025.12`, and the error number that MQL5 reports; check that `Candle_Write`
stored the candles of that month in the table that the `Candle Table` input of `Simulation_Grid`
names.

A month with no stored candles does not stop the service, and no line reports it. The replay goes on
without the candles of that month, and when no month of the period has candles, every row holds `0`
in the columns from `balance` to `pos_w`. The `begin` and `end` columns repeat the `Begin` and `End`
inputs, so the rows do not show that a month is missing either. Before comparing the rows, check the
stored candles of each month with the service `Candle_Read`, which prints the candles of one month
and which [The simulator](../mt5-tools/README.md#the-simulator) in the MetaTrader 5 tools README
describes. A missing month can be stored with `Candle_Write` before the replay is run again.

## 4. Run the grid

The three tools of this step send real orders to the account that the terminal is logged in to:

- The expert advisor `Grid_Auto` keeps the grid running. It runs a round every `Interval` seconds,
  every second by default, for as long as it is attached to its chart.
- The scripts `Grid` and `Camarilla` each run one round and end.

All three place buy limit orders on the chart's symbol, and all three can change the take profits of
open positions.

### Grid_Auto

#### Orders

In each round, `Grid_Auto` places up to `Count` buy limit orders of `0.01` lots below the ask price
of the chart's symbol. It works the orders out as follows:

1. The first order is at the highest multiple of `Gap A` that is not above the ask price, and each
   further order is `Gap A` lower.
2. The take profit of the first order is its entry plus `Exit Distance`, and the take profit of each
   further order is `Gap D` lower. These take profits fall as the entries fall, the opposite of the
   ladder in Take profits below, which replaces them once the orders open.
3. An order is not placed if its entry is not below the ask price, if its entry is below
   `Price Min`, or if an order or a position with the same name already exists.

For example, if `Count`, `Gap A`, `Exit Distance` and `Price Min` are the defaults `1`, `50`, `1000`
and `3400`:

- With an ask of `4012.30`, `Grid_Auto` places one order at `4000` with a take profit of `5000`.
- With an ask of exactly `4000.00`, the order at `4000` is not below the ask, so `Grid_Auto` places
  no order in that round.
- With an ask of exactly `3400.00`, the order at `3400` is not below the ask, and with a lower ask,
  the first order is at `3350` or lower, below `Price Min`. So while the ask is at or below `3400`,
  `Grid_Auto` places no order; lowering `Price Min` lets it place orders below `3400`.

A pending order that has not opened expires at 01:05 server time on the next day, or at 01:05 on the
Monday for an order placed on a Friday. Once an order opens, the number of positions changes, so in
the next round `Grid_Auto` sets the take profits of the positions again, as Take profits below
describes.

#### Take profits

When the number of `G` positions differs from the previous round, `Grid_Auto` sets the take profits
of all `G` positions again. The number changes when a `G` order opens or a `G` position closes.
`Grid_Auto` also counts from no positions when it starts, so it sets the take profits again in the
first round after it is attached to its chart if there are `G` positions. No input turns this off.

The new take profits come from a ladder:

1. The ladder starts at the lowest take profit that the `G` positions already have, and each further
   take profit of the ladder is `Gap D` higher.
2. `Grid_Auto` goes through the positions from the highest entry down and gives each position the
   next take profit of the ladder, so a lower entry gets a higher take profit.
3. When the next take profit is less than `Gap A` above the entry of a position, `Grid_Auto` removes
   the take profit of that position and keeps that take profit of the ladder for the next position.
   So every take profit that `Grid_Auto` sets is at least `Gap A` above its entry.

For example, let `Gap A` and `Gap D` be the defaults `50` and `100`, and let the lowest take profit
of the `G` positions be `4870`. Three positions bought at `3950`, `3900` and `3850` get the take
profits `4870`, `4970` and `5070`. If a fourth position bought at `4850` is open as well, it comes
first, because its entry is the highest. `4870` is only `20` above its entry, less than `Gap A`, so
its take profit is removed, and the three other positions get `4870`, `4970` and `5070` as before.

A position whose take profit has been removed does not close by itself, however high the price
rises. It shows `Exit: 0.00` in its `Updated:` line, described under Output below, and an empty T/P
column in the Trade tab of the terminal.

#### Output

`Grid_Auto` does not write a line for each round. It writes three kinds of lines:

- `Updated:`, for each take profit that changes, with the name, take profit, entry and volume of the
  position. When the terminal refuses the change, the line is `Request Error (<code> <description>)`
  followed by the name, take profit, volume, symbol and ticket of the position.
- `Round failed at <step>, skipped <steps>`, when a round fails for the first time or at a different
  step from the round before. `<step>` is the step of the round that failed, such as `produce` or
  `send`, and `<steps>` are the steps after it that the round did not run. While the rounds keep
  failing at the same step, no further line is written.
- `Round ran without a failure after failing at <step>`, in the first round without a failure after
  a failure.

The step in a failure line narrows down the cause. For example, a failure at `send` means that an
order was refused, and the Experts tab and the Journal tab of the terminal show the reason.
[The grid engine](../mt5-tools/README.md#the-grid-engine) in the MetaTrader 5 tools README describes
the steps of a round.

### Grid

The `Grid` script runs one round as `Grid_Auto` does and then ends. It reads the inputs of
`Grid_Auto` except `Interval` and works the orders out in the same way. It also has two inputs of
its own, `Price Max` and `Update Mode`, and it differs from `Grid_Auto` in three ways:

- It does not place an order whose entry is above `Price Max`.
- It sets the take profits again only with `Update Mode` set to `UPDATE_UE` or `UPDATE_IC`, and then
  whenever there is at least one `G` position. With `UPDATE_DC` or `UPDATE_NO`, it never sets them,
  for the reason that the next paragraph gives.
- When the next take profit of the ladder is less than `Exit Distance` above the entry of a
  position, it does not remove the take profit of that position. It skips the position, leaving its
  take profit as it is, and gives that take profit of the ladder to the next position.

`Update Mode` names the change in the number of positions since the previous round that makes the
take profits be set again: any change (`UPDATE_UE`), a rise (`UPDATE_IC`) or a fall (`UPDATE_DC`),
while `UPDATE_NO` never sets them. A script, however, runs a single round, so it has no previous
round and counts from no positions. Any `G` position that it finds therefore counts as a rise, so
only `UPDATE_UE` and `UPDATE_IC` set the take profits again, and `UPDATE_DC` and `UPDATE_NO` never
do. `Camarilla` has the same input, which works in the same way.

The script writes the inputs on one line, the result of each step of the round on another line
(`IND` for indicate, `CAL` for calculate, `PRD` for produce, `VAL` for validate, `MAP` for map,
`SND` for send and `UPD` for update), and two lines for each order: an order line and a check line
below it. The order line ends with `Valid:`, which is `true` when the order passed all its checks.
When `Valid:` is `false`, the check line shows which check failed.

### Camarilla

`Camarilla` places four buy limit orders at the Camarilla pivot points S3 and S4 of two candles:

- `CD` orders at S3 and S4 of the previous daily candle.
- `CW` orders at S3 and S4 of the previous weekly candle.

S3 and S4 are two prices below the close of a candle, calculated from its high, low and close, and
the script raises each of the four prices to the next multiple of `5` above it, so a price that is
already a multiple of `5` rises by `5`. If the script cannot read the previous daily or weekly
candle, it places no order and writes `Round failed at produce`.

The orders of `Camarilla` have no take profit, and the positions that they open do not get one by
themselves:

- `Camarilla` sets the take profits of its `C` positions, the positions whose names start with `C`,
  with a ladder, as `Grid` does, through its own inputs `Update Mode`, `Gap D` and `Exit Distance`.
- The ladder starts at the lowest take profit that the `C` positions already have. While no `C`
  position has a take profit, the ladder has no start and gives none.

So no `C` position has a take profit until one is set by hand in the terminal on one `C` position,
and until then no `C` position closes by itself. The T/P column of the Trade tab of the terminal
shows whether the `C` positions have take profits.

## 5. Look after the open positions

Four scripts read the open positions of the account, and none of them opens or closes a position.
The table below shows the positions that each script reads, what it does, and whether it changes
take profits:

| Script | Positions | What it does | Changes take profits |
|---|---|---|---|
| `Position_Calculation` | All | Lists the positions and their average entry | No |
| `Position_Update_Manual` | Without a name, with the entry below `Distribution Low` | Calculates new take profits and lists them | No |
| `Position_Update_Grid` | With `Name Prefix` in the name, `G ` by default | Sets take profits a percentage apart | **Yes** |
| `Enforce_Min_Profit` | `G` | Raises take profits that are too close to the entry | **Yes** |

### Position_Calculation

`Position_Calculation` writes one line for each open position, whatever its name, from the highest
entry down. Each position line has the form
`0000 | name | Open: … | Exit: … | Distance: … | Volume: … | Profit: …`. The columns are, in order,
the number of the line counted from `0000`, the name of the position, its entry, its take profit,
the take profit minus the entry, its volume, and `Distance` times `Volume`. A position without a
take profit shows `0.00` for `Exit`, `Distance` and `Profit`.

A last line gives `Count`, the number of positions, and `AC`, the simple average of the entries.
`AC` does not weigh the entries by volume, so `AC` can differ from the volume-weighted average entry
when the volumes differ. For example, for a position of `0.01` lots at `3900` and a position of
`0.03` lots at `3800`, `AC` is `3850`, while the average weighted by volume is
`(3900 × 0.01 + 3800 × 0.03) / 0.04 = 3825`. When there is no position, the script writes only the
`Count` line.

### Position_Update_Manual

`Position_Update_Manual` calculates new take profits for the positions opened by hand, which have no
name, and lists the positions with their new take profits without sending the take profits, so the
take profits in the terminal do not change. The script uses two prices given as inputs,
`Distribution Low` and `Distribution High`. For the positions whose entry is below
`Distribution Low`, it calculates new take profits with the same ladder as the `Grid` script, using
`Gap D` and `Exit Distance`. Of these positions, it then lists only those whose new take profit lies
between the two prices, both included, in lines of the same form as those of `Position_Calculation`,
and ends with a `Profit` line, the sum of the `Profit` values of the listed lines.

### Position_Update_Grid

`Position_Update_Grid` sets a new take profit on every position whose name contains `Name Prefix`,
`G ` by default, and sends the changes. The take profits come from the inputs `Base Price` and
`Step Percent`: counting the position with the lowest entry as `1`, the take profit of the position
`n` is `Base Price + Base Price × Step Percent / 100 × n`. For example, if `Base Price` and
`Step Percent` are the defaults `4900` and `1`, the take profits are `4949`, `4998`, `5047` and so
on from the lowest entry up, `49` apart. Because `Step Percent` is a percentage of `Base Price`, the
take profits are an equal price apart and do not grow by a percentage of the previous one. And
unlike the ladder of `Grid_Auto`, a lower entry gets a lower take profit. The script replaces every
take profit, whatever it was before.

For each position, the script writes an `Updated:` line. When the terminal refuses the change, the
script writes `Request Error (<code> <description>)` and a `Not updated` line with the position
instead. In that case, check the code and the description in the Experts tab, and the take profit of
that position in the terminal.

### Enforce_Min_Profit

`Enforce_Min_Profit` makes the take profit of every `G` position at least `Minimum Exit Distance`
above its entry; the input is `180` by default. A take profit closer to the entry than that is
raised to the entry plus `Minimum Exit Distance`, and a position without a take profit is also given
the entry plus `Minimum Exit Distance` as its take profit. For example, with the default `180`, a
`G` position bought at `3900` with a take profit of `4000` has its take profit raised to
`3900 + 180 = 4080`, because its take profit is only `100` above its entry. The script writes lines
only for the positions that it changes, and sends the changes. In the next round in which the number
of `G` positions changes, `Grid_Auto` sets the take profits of the `G` positions again with its
ladder and replaces the raised take profits.