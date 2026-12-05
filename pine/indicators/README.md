# Pine indicators

The three Pine indicators in this folder show values calculated from price and volume on a
TradingView chart, and the author uses them to study price on charts. The indicators only draw on
the chart. They place no orders, even simulated ones, and do not connect to a broker or to an
account. Running the indicators on TradingView is subject to the
[TradingView Terms of Use](https://www.tradingview.com/policies/), which also set limits on
using charts and alerts for automated trading.

This page describes what each indicator shows. The [Pine scripts](../README.md) README describes
the lint that checks the scripts and the style that the scripts follow.

Each section below starts with what the indicator shows. A list then describes what the indicator
shows with the default inputs, and a table lists the inputs with the titles that TradingView shows
and their defaults. The last line of each section names the script file.

## Alpha Volume Indicator (AVI)

Alpha Volume Indicator marks the chart bars that end with a lower-timeframe bar of high volume.
The indicator reads the bars of a lower timeframe, one second by default, of the chart's symbol.
For each chart bar, the indicator uses the last lower-timeframe bar inside the time span of the
chart bar. With the default inputs,
Alpha Volume Indicator:

- **Marks** a chart bar when the last one-second bar has a volume of at least 100 and closed at a
  price different from its open. The mark is a label with that volume, placed at the closing price
  of the one-second bar.
- **Colours** the label white when the one-second bar closed above its open, and grey when the
  one-second bar closed below its open.

Alpha Volume Indicator has this input:

| Input | Default |
|---|---|
| Volume Threshold | 100 |
| Lower Timeframe | 1 second |

The script is [`alpha-volume.pine`](alpha-volume.pine).

## Momentum Table (MMT)

Momentum Table shows RSI, the stochastic lines, the DI lines and ADX of one timeframe in a table at
the top right of the chart. The input Timeframe sets this timeframe, which can differ from the
timeframe of the chart. With the default inputs, Momentum Table:

- **Reads** the 5-minute bars of the chart's symbol.
- **Shows** six rows, labelled `RSI`, `K`, `D`, `PDI`, `MDI` and `ADX`: the 14-bar RSI, the
  stochastic %K and %D lines, the +DI and −DI lines, and ADX.
- **Calculates** %K as the 14-bar stochastic smoothed over 3 bars, and %D as %K smoothed over 3
  bars. The DI lines and ADX use 14 bars.
- **Fills** the table on the latest bar of the chart with the values of the latest 5-minute bar,
  also while that 5-minute bar is still forming.

Momentum Table has these inputs:

| Input | Default |
|---|---|
| Timeframe | 5 minutes |
| RSI Length | 14 |
| Stoch Length | 14 |
| Stoch Smoothing | 3 |
| DMI Length | 14 |

The script is [`momentum-table.pine`](momentum-table.pine).

## Dashboard (DSB)

Dashboard shows the RSI, the distance of the chart's price from an EMA, and ADX on four
timeframes, in one table. Each of the four timeframes is an input. With the default inputs,
Dashboard:

- **Shows** a row for each of the 1-hour, 4-hour, daily and weekly timeframes, labelled `H1`, `H4`,
  `D1` and `W1`.
- **Shows** three values in each row, in the columns `RSI`, `EMD` and `ADX`: the 14-bar RSI of the
  timeframe, the distance of the chart's latest close from the 50-bar EMA of the timeframe, and the
  14-bar ADX of the timeframe. The distance is (close − EMA) / EMA × 100, in percent.
- **Colours** the text of the RSI red at 70 or above and green at 30 or below. The red becomes more
  solid as the RSI rises above 70, and the green as the RSI falls below 30.
- **Colours** the text of the distance green when the close is above the EMA, and red when the close
  is below the EMA.
- **Colours** the text of ADX green at 25 or above. The green becomes more solid as ADX rises.
- **Leaves** a value in the text colour of the table, half-transparent white, when the value meets
  none of the three colour rules above.
- **Places** the table at the top right of the chart, and fills the table on the latest bar of the
  chart.

Each row shows one of the four timeframe inputs, and the label of the row is built from that
timeframe. The label is a letter for the unit followed by the number of units: `S` for seconds, `M`
for minutes, `H` for hours, `D` for days, `W` for weeks and `MN` for months. For example, a
15-minute timeframe is labelled `M15`, a 1-day timeframe `D1` and a one-month timeframe `MN1`. For a
timeframe in seconds, minutes, hours, days or weeks, the label uses the largest of these units that
divides the timeframe evenly, so a 7-day timeframe is labelled `W1` and not `D7`. Only a timeframe
given in months is labelled with `MN`.

Dashboard has these inputs. Table Position is two choices, one across the chart and one up and
down.

| Input | Default |
|---|---|
| Table Position | `right` and `top` (the options are `left`, `center` and `right`, and `top`, `middle` and `bottom`) |
| RSI Length | 14 |
| RSI Overbought | 70 |
| RSI Oversold | 30 |
| EMA Length | 50 |
| ADX Length | 14 |
| ADX Trend Level | 25 |
| Timeframe 1 | 1 hour |
| Timeframe 2 | 4 hours |
| Timeframe 3 | 1 day |
| Timeframe 4 | 1 week |

The script is [`trading-dashboard.pine`](trading-dashboard.pine).
