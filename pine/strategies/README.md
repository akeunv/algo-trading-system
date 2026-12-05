# Pine strategies

The twelve Pine strategies in this folder are sets of trading rules that the author tests on past
data in TradingView's strategy tester, to compare the results that the tester reports for each
rule. Every order on this page is a simulated order: TradingView fills the orders of a strategy
with its own simulation, on past bars and on the bar that is still forming. The strategies do not
connect to a broker or to an account, and no part of this repository places orders from them or
reads their alerts. Running the strategies on TradingView is subject to the
[TradingView Terms of Use](https://www.tradingview.com/policies/), which also set limits on
using charts and alerts for automated trading.

This page describes the settings that the strategies share in the strategy tester, the rules of
each strategy, and the alert text of their orders. The [Pine scripts](../README.md) README
describes the lint that checks the scripts and the style that the scripts follow.

## Shared settings

The twelve strategies declare the same settings for the strategy tester, so the tester starts each
test with the same capital and the same costs. The values below are the defaults that the code of
each strategy declares, and the properties of the strategy tester in TradingView can change them:

| Setting | Value |
|---|---|
| Initial capital | 100,000 |
| Commission | 0.012 per contract |
| Slippage | 0 |
| Size of each entry | 10 % of the equity |

Two strategies set the size of an entry themselves. Intraday Momentum Cross always uses the value
of its input Quantity. Session Technical Rating sizes each entry from an amount at risk when its
input Risk-based position sizing is on, as its section describes. The input is off by default.

Most strategies have rules for both buy entries and sell entries, and the section of a strategy
with buy entries only says so. In Pine, a sell entry made with `strategy.entry` while a buy
position is open closes the buy position and opens a sell position. A buy entry turns a sell
position around in the same way.

On past bars, the strategy tester runs each strategy once per bar. On the bar that is still forming,
each strategy runs again on every price update, because each strategy sets `calc_on_every_tick`.
Some rules check `barstate.isconfirmed`, so they apply only on a bar that has closed. The sections
below say "on a closed bar" for these rules. A rule without these words can also apply on a price
update of the bar that is still forming.

## How each strategy is described

Each section below first says in a few sentences what the strategy tests. A list then gives the
rules of the strategy with the default inputs: the condition for a buy entry, the condition for a
sell entry, the exit, and what the strategy draws on the chart. Paragraphs after the list describe
how other values of the inputs change the rules. A table then lists the inputs with the titles that
TradingView shows and their defaults, and the last line of the section names the script file.

The rules use these terms:

- The entry bar is the bar on which the strategy places the entry. Its closing price is the value
  of `close` when the strategy places the entry.
- The entry price is the price at which the strategy tester filled the entry, which can differ
  from the closing price of the entry bar.
- The exchange time zone is the time zone of the exchange of the chart's symbol, which can differ
  from the time zone that the chart shows.
- A take profit lies above the price that it is measured from for a buy, and below that price for
  a sell. A stop loss lies below that price for a buy, and above that price for a sell.

## Alpha Volume (AVS)

Alpha Volume tests entries in the direction of a bar with a high volume. With the default inputs,
the rules of Alpha Volume are:

- **Buy entry:** a bar that closes above its open, with a volume of at least 140.
- **Sell entry:** a bar that closes below its open, with a volume of at least 140.
- **Exit:** a take profit 4 % or a stop loss 2 % from the closing price of the entry bar.
- **Chart:** a label with the volume on each entry bar, white for a buy and grey for a sell.

Alpha Volume has these inputs:

| Input | Default |
|---|---|
| Volume Threshold | 140 |
| Profit % | 4.0 |
| Stop % | 2.0 |

The script is [`alpha-volume.pine`](alpha-volume.pine).

## Bullish Overnight Hold (BOH)

Bullish Overnight Hold tests holding a buy position overnight, from late in a trading day to early
on the next trading day. Entries are allowed only in a month that follows a month whose monthly
candle closed above its open. The strategy has buy entries only. With the default inputs, the
rules of Bullish Overnight Hold are:

- **Buy entry:** a bar from 16:50 to 17:00 in the exchange time zone, when the monthly candle of the
  previous month closed above its open.
- **Exit:** whichever comes first of a bar from 08:25 to 08:30 in the exchange time zone, a take
  profit 4.5 % from the entry price, and a stop loss 2 % from the entry price.

Bullish Overnight Hold draws nothing on the chart. It has these inputs:

| Input | Default |
|---|---|
| Entry Session | 16:50 to 17:00, exchange time zone |
| Exit Session | 08:25 to 08:30, exchange time zone |
| Profit % | 4.5 |
| Stop % | 2.0 |

The script is [`bullish-overnight-hold.pine`](bullish-overnight-hold.pine).

## EMA Plus RSI (EPR)

EMA Plus RSI tests entries on a cross of a fast and a slow EMA, when the RSI confirms the direction
and the ATR is above a minimum. With the default inputs, the rules of EMA Plus RSI are:

- **Buy entry:** the 5-bar EMA crosses above the 13-bar EMA, the 7-bar RSI is above 55 and the
  14-bar ATR is above 0.5 in price units.
- **Sell entry:** the 5-bar EMA crosses below the 13-bar EMA, the RSI is below 45 and the ATR is
  above 0.5.
- **Exit:** a take profit, a stop loss or a trailing stop, whichever the price reaches first. The
  take profit is 1.6 times the ATR from the closing price of the entry bar, and the stop loss is
  0.8 times the ATR from the same price.
- **Trailing stop:** starts when the price has moved 0.5 times the entry bar's ATR from the entry
  price in the direction of the position. The trailing stop then stays 0.5 times the entry bar's
  ATR behind the best price since the entry: the highest price for a buy, and the lowest price for
  a sell. The take profit and the stop loss stay in place.
- **Chart:** the 5-bar EMA in grey and the 13-bar EMA in white.

EMA Plus RSI has these inputs:

| Input | Default |
|---|---|
| Fast EMA Length | 5 |
| Slow EMA Length | 13 |
| RSI Length | 7 |
| RSI Bull Level | 55 |
| RSI Bear Level | 45 |
| ATR Length | 14 |
| Minimum ATR | 0.5 |
| Take Profit (x ATR) | 1.6 |
| Stop Loss (x ATR) | 0.8 |
| Trailing Stop (x ATR) | 0.5 |

The script is [`ema-plus-rsi.pine`](ema-plus-rsi.pine).

## Hull Trend (HTS)

Hull Trend tests following the direction of a Hull moving average. The Hull moving average is
rising when it is above its value a set number of bars earlier, 2 bars by default, and falling when
it is below that value. The input Strategy Direction is `BUY` by default, so by default the
strategy has buy entries only. With the default inputs, the rules of Hull Trend are:

- **Buy entry:** on a closed bar, the 50-bar Hull moving average is rising and the 14-bar ADX is at
  least 0. The ADX threshold of 0 lets every bar pass.
- **Exit:** on a closed bar, the Hull moving average is falling. Without waiting for the bar to
  close, the buy position also exits when the price falls to a stop 1.5 % below the closing price
  of the entry bar.
- **Chart:** the Hull moving average and its value 2 bars earlier as a band, white while the Hull
  moving average is rising and grey while it is falling.

With Strategy Direction set to `ALL`, a falling Hull moving average on a closed bar is also a sell
entry, with a stop 1.5 % above the closing price of the entry bar. With `SELL`, the strategy has
sell entries only, and a rising Hull moving average is only the exit of the sell position.

Hull Trend has these inputs:

| Input | Default |
|---|---|
| Strategy Direction | `BUY` (the options are `BUY`, `SELL` and `ALL`) |
| Source | close |
| Hull Length | 50 |
| Hull Lookback | 2 |
| Hull Line Thickness | 1 |
| ADX Length | 14 |
| ADX Threshold | 0 |
| Stop % | 1.5 |

The script is [`hull-trend.pine`](hull-trend.pine).

## Intraday Momentum Cross (IMC)

Intraday Momentum Cross tests entries on a cross of two SMAs when the RSI, the stochastic lines and
the DI lines confirm the direction, with an exit at a set time of day. By default, %K is the 14-bar
stochastic smoothed over 3 bars, %D is %K smoothed over 3 bars, and the DI lines use 14 bars. With
the default inputs, the rules of Intraday Momentum Cross are:

- **Buy entry:** on a closed bar, the 9-bar SMA crosses above the 21-bar SMA, the 14-bar RSI is
  above 55, the stochastic %K line is above 20 and above the %D line, and the +DI line is at least
  25.
- **Sell entry:** on a closed bar, the 9-bar SMA crosses below the 21-bar SMA, the RSI is below 45,
  %K is below 80 and below %D, and the −DI line is at least 25.
- **Session and size:** entries only in the trading session, which covers the whole day from Monday
  to Friday, with a quantity of 1 for each entry.
- **Exit:** a take profit 2 % or a stop loss 1 % from the closing price of the entry bar. On every
  bar that opens at 18:00 in the exchange time zone, the strategy cancels the take profit and the
  stop loss and closes any open position. On a chart whose bars do not open at 18:00, this exit
  does not happen.
- **Chart:** the 9-bar SMA in grey and the 21-bar SMA in white. While a position is open, the
  strategy also draws lines at the entry price in blue, the stop loss in red and the take profit in
  green, and shades the space between the entry line and each of the other two lines.

Intraday Momentum Cross has these inputs. TradingView shows the inputs from Fast MA Length to DMI
Threshold under the heading Signals.

| Input | Default |
|---|---|
| Trading Session | the whole day, Monday to Friday, exchange time zone |
| Session Close Hour | 18 |
| Session Close Minute | 0 |
| Quantity | 1 |
| Profit % | 2.0 |
| Stop % | 1.0 |
| Fast MA Length | 9 |
| Slow MA Length | 21 |
| RSI Length | 14 |
| RSI Bull Level | 55 |
| RSI Bear Level | 45 |
| Stoch Length | 14 |
| Stoch Smoothing | 3 |
| Stoch Overbought | 80 |
| Stoch Oversold | 20 |
| DMI Length | 14 |
| DMI Threshold | 25 |

The script is [`intraday-momentum-cross.pine`](intraday-momentum-cross.pine).

## Moving Average Line Cross (MALC)

Moving Average Line Cross tests entries on a cross of two SMAs. With the default inputs, the rules
of Moving Average Line Cross are:

- **Buy entry:** on a closed bar, the 9-bar SMA crosses above the 21-bar SMA.
- **Sell entry:** on a closed bar, the 9-bar SMA crosses below the 21-bar SMA.
- **Exit:** a take profit 5 % or a stop loss 2 % from the closing price of the entry bar.
- **Chart:** the 9-bar SMA in grey and the 21-bar SMA in white.

Moving Average Line Cross has these inputs:

| Input | Default |
|---|---|
| Fast MA Length | 9 |
| Slow MA Length | 21 |
| Profit % | 5.0 |
| Stop % | 2.0 |

The script is [`moving-average-line-cross.pine`](moving-average-line-cross.pine).

## Open Range Breakout (ORB)

Open Range Breakout tests entries on a close beyond the price range of an opening period, in the
trading session that follows the period. With the default inputs, the rules of Open Range Breakout
are:

- **Range:** the highest high and the lowest low from 09:30 to 10:30 in the exchange time zone,
  recorded each day. The strategy draws both levels as lines that extend to the latest bar until
  the next opening period.
- **Buy entry:** on a closed bar in the trading session, from 10:30 to 06:00 on the next day in the
  exchange time zone, the close crosses above the high of the range.
- **Sell entry:** on a closed bar in the trading session, the close crosses below the low of the
  range.
- **Exit:** a buy position exits only by a sell entry, which turns the position around, and a sell
  position exits only by a buy entry. Open Range Breakout has no take profit and no stop loss.

Open Range Breakout has these inputs:

| Input | Default |
|---|---|
| Open Range | 09:30 to 10:30, exchange time zone |
| Trading Session | 10:30 to 06:00, exchange time zone |
| Range Top Color | white, 50 % transparent |
| Range Bottom Color | white, 50 % transparent |

The script is [`open-range-breakout.pine`](open-range-breakout.pine).

## RSI Buy (RSB)

RSI Buy tests a buy entry when the RSI rises out of the oversold zone, with an exit when the RSI
falls back into the oversold zone or reaches the overbought level. The strategy has buy entries
only. With the default inputs, the rules of RSI Buy are:

- **Buy entry:** on a closed bar, the 14-bar RSI crosses 30 from below.
- **Exit:** on a closed bar, the RSI crosses 30 from above. Without waiting for the bar to close,
  the position also exits when the RSI crosses 69 from below.

RSI Buy draws nothing on the chart. It has these inputs:

| Input | Default |
|---|---|
| RSI Length | 14 |
| Overbought | 69.0 |
| Oversold | 30.0 |

The script is [`rsi-buy.pine`](rsi-buy.pine).

## RSI Divergence (RSD)

RSI Divergence tests a buy entry on a bullish divergence between price and RSI, with an exit on a
trailing stop by default. The strategy has buy entries only.

The strategy finds a divergence by comparing a window of the last bars, 20 bars by default, with
the window of the same length just before it. A bar is a bullish divergence when all four of these
conditions hold:

- the low of the bar is the lowest low of the last window,
- this low is below the lowest low of the window before,
- the lowest RSI of the last window is above the lowest RSI of the window before,
- and the lowest RSI of the window before is below the oversold level, 30 by default.

With the default inputs, the rules of RSI Divergence are:

- **Buy entry:** a closed bar that is a bullish divergence of the 14-bar RSI, when no position is
  open.
- **Trailing stop:** on each bar, the stop is 5 % of the closing price below the low of the bar,
  and the stop only rises.
- **Exit:** the close crosses below the trailing stop, and the whole position exits.
- **Partial exit:** on a closed bar where the RSI crosses above 70 while the whole position is still
  open, 50 % of the position exits, and a stop at the entry price covers the rest.
- **Chart:** the RSI with lines at 50, 70 and 30 and circles on the RSI at every bar that is a
  bullish or bearish divergence, in a pane of its own below the price chart, and the trailing stop
  as a line on the price chart.

The input Trailing StopLoss Type changes the exit. With `ATR`, the distance of the trailing stop is
5 times the 14-bar ATR instead of 5 % of the closing price. With `NONE`, there is no trailing stop,
and the whole position exits when the RSI crosses above 70 or on a bearish divergence. A bar is a
bearish divergence when its high is the highest high of the last window, this high is above the
highest high of the window before, and the highest RSI of the last window is below the highest RSI
of the window before.

Four inputs are on by default, and turning one of them off removes a part of the rules:

- Turning off Enable Bullish removes the bullish divergences, so the strategy makes no entries.
- Turning off Enable Bearish removes the bearish divergences. Bearish divergences end a position
  only when Trailing StopLoss Type is `NONE`.
- Turning off Enable Partial Profit removes the partial exit. With `ATR` or `PERCENT`, the strategy
  still sets a stop at the entry price for the whole position when the RSI crosses above 70.
- Turning off Enable Break Even removes both the partial exit and the stop at the entry price.

RSI Divergence has these inputs:

| Input | Default |
|---|---|
| RSI Source | close |
| RSI Length | 14 |
| Overbought | 70 (the smallest value allowed is 70) |
| Oversold | 30 |
| Divergence Window | 20 |
| Enable Bullish | on |
| Enable Bearish | on |
| Enable Break Even | on |
| Enable Partial Profit | on |
| Partial Profit % | 50 |
| Trailing StopLoss Type | `PERCENT` (the options are `ATR`, `PERCENT` and `NONE`) |
| Stop Loss Factor | 5 |
| ATR Length for Trailing Stop | 14 |

The script is [`rsi-divergence.pine`](rsi-divergence.pine).

## Session Technical Rating (STR)

Session Technical Rating tests entries on the total rating of TradingView's `TechnicalRating`
library in a set session of the day, with a stop and a target at distances from the entry price.
The library returns the total rating together with a rating of oscillators and a rating of moving
averages, and the strategy uses only the total rating. The strategy imports the library with
`import TradingView/TechnicalRating/3`, and the library's code is not part of this repository.

With the default inputs, the rules of Session Technical Rating are:

- **Buy entry:** on a closed bar from 07:00 to 20:00 in the exchange time zone, the total rating is
  above 0.3.
- **Sell entry:** on a closed bar in the same session, the total rating is below −0.3.
- **Exit:** a stop 3 times the 14-bar ATR from the entry price, or a target 20 times the ATR from
  the entry price. The strategy sets the stop and the target again on every bar with the ATR of
  that bar, so both move as the ATR changes.
- **Chart:** the stop, in white for a buy position and in grey for a sell position, and the target
  in green. A table at the right of the chart shows the entry price (E), the stop (S) and the
  target (T).

The input Bracket mode set to `Percent` makes each distance its factor in percent of the entry
price instead, 3 % for the stop and 20 % for the target. When the input Risk-based position sizing
is on, the size of each entry is the amount at risk, 0.5 % of the equity, divided by 3 times the
ATR. This size uses the ATR also when Bracket mode is `Percent`.

Session Technical Rating has these inputs:

| Input | Default |
|---|---|
| Session (exchange timezone) | 07:00 to 20:00, exchange time zone |
| Entry rating threshold | 0.3 |
| Bracket mode | `ATR` (the options are `Percent` and `ATR`) |
| Stop factor | 3.0 |
| Target factor | 20.0 |
| ATR Length | 14 |
| Risk-based position sizing | off |
| Risk per trade (% of equity) | 0.5 |

The script is [`session-technical-rating.pine`](session-technical-rating.pine).

## Stochastic RSI (SRS)

Stochastic RSI tests entries on a cross of the stochastic RSI lines in the oversold or the
overbought zone, in two sessions of the day. The strategy draws its lines in a pane of its own below
the chart. By default, %K is the 14-bar stochastic of the 14-bar RSI smoothed over 5 bars, and %D is
%K smoothed over 5 bars. The two sessions run from Monday to Friday, from 15:00 to 18:00 and from
21:00 to midnight in UTC+9 by default.

With the default inputs, the rules of Stochastic RSI are:

- **Buy entry:** in a session, %K crosses above %D while %K is below 20.
- **Sell entry:** in a session, %K crosses below %D while %K is above 80.
- **Exit:** any position exits on a bar outside the two sessions. In a session, a buy position
  exits on a bar where %K is above 80, and a sell position on a bar where %K is below 20.
- **Chart:** %K in grey and %D in white, with dotted lines at 80 and 20 and the zone between the
  two dotted lines shaded. An up triangle marks each bar where %K crosses above %D while %K is
  below 20, and a down triangle marks each bar where %K crosses below %D while %K is above 80.
  Both kinds of triangle also appear outside the sessions.

Stochastic RSI has these inputs. The two session inputs use the UTC offset of the input UTC (+/-),
not the time zone of the exchange.

| Input | Default |
|---|---|
| Stoch Length | 14 |
| RSI Length | 14 |
| K Smoothing | 5 |
| D Smoothing | 5 |
| Overbought | 80 |
| Oversold | 20 |
| Trading Session A | 15:00 to 18:00, Monday to Friday |
| Trading Session B | 21:00 to midnight, Monday to Friday |
| UTC (+/-) | 9 |

The script is [`stochastic-rsi.pine`](stochastic-rsi.pine).

## Super Trend (STS)

Super Trend tests following the direction of the SuperTrend that Pine's `ta.supertrend` calculates,
with the position turned around at each change of direction. With the default inputs, the
SuperTrend uses a 14-bar ATR and a factor of 3, and the rules of Super Trend are:

- **Buy entry:** on a closed bar, the SuperTrend direction turns up.
- **Sell entry:** on a closed bar, the SuperTrend direction turns down.
- **Exit:** a position exits only when the next change of direction turns the position around.
  Super Trend has no take profit and no stop loss.
- **Chart:** the SuperTrend line, white while the direction is up and grey while it is down.

Super Trend has these inputs:

| Input | Default |
|---|---|
| ATR Period | 14 |
| Factor | 3 |

The script is [`super-trend.pine`](super-trend.pine).

## Alerts

Each strategy attaches a short alert text to every entry and every exit. The text describes a
simulated order. An alert is a feature of
TradingView: when a user creates an alert on a strategy, TradingView shows the text of each
simulated order that fills while the alert is active. No part of this repository creates, receives
or reads these alerts.

### The alert text

A function named `alert_text` builds the text. Every strategy defines `alert_text` with the same
code, except for the short title. This is the function of Moving Average Line Cross:

```
alert_text(action) =>
    price = str.tostring(close, format.mintick)
    "MALC: " + action + " at " + price
```

The text gives the short title of the strategy, what the order does and a price:

```
MALC: buy at 2345.67
```

The price is the value of `close` on the bar where the strategy places or updates the order: the
closing price of a bar that has closed, or the latest price of the bar that is still forming. An
exit that a strategy sets on the entry bar, such as the take profit and stop loss of MALC, therefore
carries the price of the entry bar, not the price at which the exit fills.

### How an alert gets the text

The `//@strategy_alert_message` directive at the top of every strategy sets the message of an alert
created on the strategy to `{{strategy.order.alert_message}}`. TradingView replaces this placeholder
with the alert text of the order that filled. An entry passes its alert text in `alert_message`. An
exit passes its alert text in `alert_message`, or in `alert_profit` and `alert_loss` for the take
profit and the stop loss of `strategy.exit`. For example, the buy exit of Moving Average Line Cross
gives both its take profit and its stop loss an alert text:

```
strategy.exit(
    id              = "ST",
    from_entry      = "B",
    limit           = close * (1 + in_percent_profit * 0.01),
    stop            = close * (1 - in_percent_stop   * 0.01),
    comment_loss    = "SL",
    comment_profit  = "Close",
    alert_loss      = alert_text("close long"),
    alert_profit    = alert_text("close long")
)
```

### The actions of each strategy

The action is the word in the alert text that names what the simulated order does. The table below
lists the actions of each strategy, for its entries and for its exits:

| Strategy | Entries | Exits |
|---|---|---|
| Alpha Volume (AVS) | `buy`, `sell` | `close long`, `close short` |
| Bullish Overnight Hold (BOH) | `buy` | `close` |
| EMA Plus RSI (EPR) | `buy`, `sell` | `close` |
| Hull Trend (HTS) | `buy`, `sell` | `close long`, `close short` |
| Intraday Momentum Cross (IMC) | `buy`, `sell` | `close`, `close long`, `close short` |
| Moving Average Line Cross (MALC) | `buy`, `sell` | `close long`, `close short` |
| Open Range Breakout (ORB) | `buy`, `sell` | `close long`, `close short` |
| RSI Buy (RSB) | `buy` | `close` |
| RSI Divergence (RSD) | `buy` | `close long`, `close 50% of long` |
| Session Technical Rating (STR) | `buy`, `sell` | `close` |
| Stochastic RSI (SRS) | `buy`, `sell` | `close`, `close long`, `close short` |
| Super Trend (STS) | `buy`, `sell` | no exits |

In Hull Trend, the actions depend on Strategy Direction. With `BUY`, a falling Hull moving average
ends the buy position with the action `close long`. With `SELL`, a rising Hull moving average ends
the sell position with the action `close short`. With `ALL`, a rising Hull moving average has the
action `buy` and a falling one has the action `sell`. The stop of 1.5 % always has the action
`close long` for a buy position and `close short` for a sell position.

In Intraday Momentum Cross, the exit at the set time of day has the action `close`, because the
exit closes a buy position and a sell position alike.
