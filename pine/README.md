# Pine scripts

This folder holds twelve strategies and three indicators for TradingView charts, written in Pine
Script v6. The author uses the indicators to study price on charts. The strategies are sets of
trading rules that the author tests on past data in TradingView's strategy tester, to compare the
results that the tester reports for each strategy. Every order of a strategy is a simulated order
that TradingView fills itself, and the scripts do not connect to a broker or to an account.

The author compiles each script in the TradingView editor. A lint written in Python adds a check
that runs without TradingView, on the author's computer and in CI on GitHub Actions. The lint checks
the fifteen scripts for the line length, spaces and tabs, the alignment in columns, comments, the
first line, and the names of the inputs and the files. The lint also finds one mistake that is easy
to miss when a script is read: a call to a function of Pine's `ta` namespace, such as
`ta.crossover`, that Pine may not run on every bar. Tests check that the lint reports each of its
rules, and that the input tables of the strategy and indicator pages match the scripts.

The scripts run on TradingView. Apart from the lint and its tests, no part of this repository uses
the scripts or their alerts. Running the scripts on TradingView is subject to the
[TradingView Terms of Use](https://www.tradingview.com/policies/), which also set limits on using
charts and alerts for automated trading.

## Checking the scripts

The lint [`pine_lint.py`](pine_lint.py) reads the scripts as text and does not compile them. The
table below lists the rules of the lint with the name that the lint prints for each rule:

| Rule | The lint reports |
|---|---|
| `line-length` | A line longer than 80 characters |
| `whitespace` | A line that ends with a space or holds a tab |
| `comment` | A line that holds `//` outside a string, also after code, and does not start with `//@` |
| `version` | A script whose first line is not `//@version=6` |
| `alignment` | A line where the code after a gap of two or more spaces starts in a column whose number is not a multiple of four, with the columns numbered from `0`, and where neither the line above nor the line below has code that starts in the same column after a space |
| `conditional-ta` | A line where a `ta.*` call comes anywhere after `and`, `or`, `?` or `:` (but not `:=`) |
| `input-name` | An input whose name does not start with `in_` |
| `file-name` | A file name that is not in kebab case, such as `rsi-buy.pine` |

The `conditional-ta` rule finds a mistake that is easy to miss when a script is read. Pine evaluates
the right side of `and` and `or`, and one branch of `?:`, only when the result needs it. A `ta.*`
function keeps the values that it received on earlier calls, and Pine records these values only on
the bars where the call runs. For example, `ta.crossover(rsi, in_oversold)` compares the values of
`rsi` and `in_oversold` on the current bar with the values from the previous bar on which the call
ran. When Pine skips the call on some bars, the previous values come from an older bar, so the
function can report a cross that the chart does not show, or miss a cross that the chart shows. The
rule reads only the text of the line, so it also reports a `ta.*` call that Pine evaluates on every
bar, such as a call in the second argument of a function whose first argument holds `or`. For
example, the lint reports the first line below. The two lines after it give `is_cross_up` the same
value and call `ta.crossover` on every bar:

```
is_cross_up = barstate.isconfirmed and ta.crossover(rsi, in_oversold)

is_rsi_cross    = ta.crossover(rsi, in_oversold)
is_cross_up     = barstate.isconfirmed and is_rsi_cross
```

The lint does not check the order of the blocks of a script, the four blank lines between the blocks
or the colours, all of which [Style](#style) describes. For each problem, the lint prints a line
with the file name, the line number, the name of the rule and a message. The lint then prints the
number of files checked and the number of problems found. The lint exits with code `1` when the lint
found at least one problem, and with code `0` otherwise. This report comes from a copy of
`rsi-buy.pine` with a comment and the first line of the example above:

```
rsi-buy.pine:51: comment: comments are not used; only //@ directives
rsi-buy.pine:53: conditional-ta: call ta.* on every bar, not inside and/or/?:
1 files checked, 2 issues
```

## Setup

The lint needs Python 3.11 or newer and uses only the Python standard library. The tests and the
code checks need the tools of the `dev` extra.

To set up the lint and run it over every script in `strategies` and `indicators`, run these commands
from the repository root:

```powershell
cd pine

python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"

.venv\Scripts\python pine_lint.py
```

To check particular scripts only, run `pine_lint.py` from the `pine` folder with the paths of the
scripts.

## Tests

The tests write a small script that follows every rule into a temporary folder, and one test checks
that the lint reports no problem for the small script. For each rule, a test changes the small
script to break the rule on purpose, and checks that the lint reports the rule. Another test checks
that a column that matches the line above is not reported as misaligned. One more test runs the lint
over the real scripts and checks that the lint finds no problem.

Other tests read the inputs that each script declares and compare them with the input table of the
script on [Pine strategies](strategies/README.md) or [Pine indicators](indicators/README.md). The
tests check that each script has a section, that its table lists the title of every input, and that
the table gives the default of each input whose default is a number, on or off, or a choice from a
list. The tests do not compare the defaults of times, timeframes, colours and sources, which the
tables write for readers, such as "16:50 to 17:00, exchange time zone".

To run the tests and the code checks, run these commands from this folder:

```powershell
.venv\Scripts\python -m pytest
.venv\Scripts\python -m ruff check .
.venv\Scripts\python -m ruff format --check .
.venv\Scripts\python -m mypy
```

`ruff format` leaves out the tests, because their code is aligned in columns by hand. `ruff check`
still lints the tests. [`Test_Pipeline.ps1`](../scripts/Test_Pipeline.ps1) runs the four checks
above and the lint, together with the checks of the other components of the repository. CI runs the
four checks and the lint of this folder on pushes to `main` and on pull requests, as
[How CI runs](../docs/testing.md#how-ci-runs) in Testing and CI describes.

## Strategies

The twelve strategies are listed below with the short title of each strategy in parentheses.
[Pine strategies](strategies/README.md) describes the rules of each strategy, the settings that the
strategies share in the strategy tester, and the alert text of their orders.

- **Alpha Volume (AVS)** tests entries in the direction of a bar whose volume reaches a threshold.
- **Bullish Overnight Hold (BOH)** tests holding a buy position overnight, from a short entry
  window to a short exit window, in a month that follows a month whose monthly candle closed above
  its open.
- **EMA Plus RSI (EPR)** tests entries on a cross of two EMAs when RSI confirms the direction and
  ATR is above a minimum.
- **Hull Trend (HTS)** tests following the direction of a Hull moving average.
- **Intraday Momentum Cross (IMC)** tests entries on a cross of two SMAs when RSI, the stochastic
  lines and the DI lines confirm the direction, with an exit at a set time of day.
- **Moving Average Line Cross (MALC)** tests entries on a cross of two SMAs.
- **Open Range Breakout (ORB)** tests entries on a close beyond the high or the low of the price
  range in a set opening period.
- **RSI Buy (RSB)** tests a buy entry when RSI crosses the oversold level from below.
- **RSI Divergence (RSD)** tests a buy entry on a bullish divergence between price and RSI whose
  earlier RSI low is below the oversold level.
- **Session Technical Rating (STR)** tests entries on the total rating of TradingView's
  `TechnicalRating` library in a set session of the day: a buy entry when the rating is above a
  threshold, and a sell entry when the rating is below the negative of the threshold.
- **Stochastic RSI (SRS)** tests entries on a cross of the stochastic RSI lines in the overbought or
  the oversold zone, in two set sessions of the day.
- **Super Trend (STS)** tests turning the position around at each turn of the SuperTrend
  direction.

## Indicators

The three indicators only draw marks and tables on the chart, and place no orders, even simulated
ones. [Pine indicators](indicators/README.md) describes what each indicator shows.

- **Alpha Volume Indicator (AVI)** marks the chart bars whose last bar on a lower timeframe, one
  second by default, has a volume of at least a threshold.
- **Momentum Table (MMT)** shows RSI, the stochastic lines, the DI lines and ADX of a chosen
  timeframe in a table.
- **Dashboard (DSB)** shows RSI, the distance from an EMA and ADX on four timeframes, in a table.
  The timeframes are 1-hour, 4-hour, daily and weekly by default.

## Style

The scripts follow one layout: the `strategy()` or `indicator()` declaration, the inputs, the helper
functions, the calculations, the entries and exits of a strategy and the plots or tables, with four
blank lines between these blocks. Hull Trend declares its constants before the inputs, and Session
Technical Rating imports its library before the inputs. Each input has the `in_` prefix and is
written over several lines, and consecutive lines of the same shape are aligned in columns. The
code has no comments, only the `//@` directives at the top. Where a strategy, or the Alpha Volume
Indicator, marks direction on the chart, `#FFFFFF90` marks bullish signals, buy entries and the
slower of two moving-average lines that a script plots, and `#80808090` marks bearish signals,
sell entries and the faster line.
