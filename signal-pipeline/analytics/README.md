# Analytics

Analytics compares the trading desk's strategies by their closed trades. The analytics code reads
the trade history of a MetaTrader 5 account and picks out the trades that the desk opened for each
strategy. The code then lays the strategies out side by side, in a summary table and a table of
monthly profit. The analytics code only reads the history: it places no orders, and it does not log
in to the terminal. Analytics is not part of the order path: it reads the trades after they have
closed, as [The signal pipeline](../../docs/architecture.md#the-signal-pipeline) in Architecture
shows.

Analytics has two parts. The module [`trade_history.py`](trade_history.py) reads the trades and
builds the two tables, and the tests check this module. The notebook
[`trade_review.ipynb`](trade_review.ipynb) holds the inputs, calls the module and shows the tables.
By default, the notebook runs on synthetic trades, so it needs no terminal and no account.

## Reading the closed trades

MetaTrader 5 records each trade as deals: one deal that opens the position, and one or more deals
that close it. The trading desk sends the strategy name as the comment of each opening order, as
[How a signal is handled](../trading-desk/README.md#how-a-signal-is-handled) in the trading desk
README describes. MetaTrader 5 keeps that comment on the opening deal. The desk sends its closing
orders without a comment, so `trade_history.py` finds the strategy of a trade on the opening deal.

`closed_trades(api, symbol, begin, end, strategies)` reads the deals of one symbol between the
times `begin` and `end`, and returns the closed trades as a pandas table. `api` is the
`MetaTrader5` module, which the tests replace with a fake. For each closing deal among these deals,
`closed_trades` looks up the opening deal of the same position among all deals of the account, not
only between `begin` and `end`. The function keeps the trade when the comment of the opening deal is
one of the names in `strategies`, and leaves the trade out when no opening deal is found.
`strategies` is a list of strategy names, in the same form as the comments that the desk writes on
the opening orders. Each closing deal that is kept becomes one row with four columns: `time` (the
time of the closing deal), `name` (the strategy name), `price_open` (the price of the opening deal)
and `profit`. The rows are sorted by strategy name and then by time.

The times that `closed_trades` takes and returns are times on the clock of the trade server.
MetaTrader 5 records each deal time on this clock, and the clock can differ from UTC and from the
clock of the computer that runs the notebook. The caller gives `begin` and `end` as `datetime`
values without a time zone, on the clock of the trade server, and the `time` column holds the
closing time on the same clock. MetaTrader 5 stores each deal time as a count of seconds, and the
count treats the reading of the server clock as a UTC time. `closed_trades` therefore attaches UTC
as the time zone of `begin` and `end` before it passes them to `history_deals_get`, and the clock
readings stay the same. Without the attached time zone, the `MetaTrader5` module reads `begin` and
`end` in the time zone of the computer, and the window from `begin` to `end` moves by the difference
between that time zone and UTC. `closed_trades` raises a `ValueError` when `begin` or `end` has a
time zone.

These rules decide which trades become rows:

- A trade belongs to the window when its closing deal is between `begin` and `end`, even if the
  position was opened before `begin`.
- An entry that opens several positions gives one row for each position. For example, each
  entry of the strategy BOH opens three positions, one for each take profit that the desk's
  `strategies.toml` lists for BOH.
- A position that is closed in several parts, for example by hand in the terminal, gives one row
  for each part.
- A position that is still open has no closing deal, so it has no row.
- Trades with other comments, such as manual trades and the trades of other expert advisors, have
  no row.

The profit of a row is the `profit` field of the closing deal. MetaTrader 5 records the commission
and the swap in separate fields of each deal, and `closed_trades` does not add them to the profit.

To read the history of a real account, the notebook first calls `connect(api)`. `connect` connects
to the MetaTrader 5 terminal on the computer that runs the notebook and does not log in, so the
history that `closed_trades` reads is the history of the account already logged in to the terminal.
When the desk uses this terminal too, the terminal stays logged in to the desk's account. When
`initialize` of the `MetaTrader5` package returns `False`, `connect` raises `ConnectionError` with
the error from `last_error()`. Because `connect` does not log in, the notebook holds no account
number and no server name, as
[Configuration and secrets](../../docs/security-design.md#configuration-and-secrets) in the security
design describes.

## Comparing strategies

Two functions turn the rows of `closed_trades` into tables: `compare(trades, strategies)` and
`monthly_profit(trades, strategies)`. Both functions list the strategies in the order of
`strategies`, and leave out the rows of `trades` whose name is not in `strategies`. A strategy
without rows in `trades` still has its row in `compare` and its column in `monthly_profit`, so a
strategy that did not trade stays visible.

`compare` returns one row per strategy. A trade with a profit above zero counts as a win, and a
trade with a profit below zero counts as a loss. A trade that closed with a profit of exactly zero
is neither a win nor a loss. A value that has nothing to measure is empty (`NaN`), such as the
average loss of a strategy without losing trades. A strategy without trades has `0` in `trades`,
`wins`, `profit` and `max_drawdown`, and `NaN` in the other columns.

The table below lists the columns of `compare`:

| Column | Meaning |
|---|---|
| `trades` | The number of rows of the strategy, one for each closing deal |
| `wins`, `win_rate` | The number of wins, and the number of wins divided by `trades` |
| `profit`, `average` | The total profit, and the average profit per trade |
| `average_win`, `average_loss` | The average profit of the wins, and the average profit of the losses |
| `profit_factor` | The total profit of the wins divided by the total loss of the losses, taken as a positive number. It is `0` with losses and no wins, infinite with wins and no losses, and `NaN` with no wins and no losses |
| `max_drawdown` | The largest fall of the cumulative profit, in the order of the closing times, below its highest value so far, as a positive number. The highest value so far starts at `0`, the cumulative profit before the first trade, so a strategy whose first trades lose has a drawdown from the start. For example, profits of `-5` and then `2` give a `max_drawdown` of `5` |

`monthly_profit` returns the total profit of each month, with one row per month and one column per
strategy. A trade counts in the month of its closing deal, by the clock of the trade server. The
table has a row only for the months in which at least one trade closed. A strategy without trades in
a month has `0` in that month's row. Without any trades, `monthly_profit` returns an empty table
that still has one column per strategy.

## The notebook

The notebook shows the two tables for a list of strategies and a time window. The first code cell
of the notebook holds the inputs:

```python
LIVE        = False
SYMBOL      = "XAUUSD"
BEGIN, END  = datetime(2026, 1, 1), datetime(2026, 11, 21)
STRATEGIES  = ["BOH", "MALC", "RSB", "RSD", "SRS"]
```

The inputs work as follows:

- `LIVE` chooses where the trades come from. With `False`, the default, the notebook makes 200
  synthetic trades from a fixed random seed. The trades are spread at random over the window and
  over the strategies in `STRATEGIES`. With `True`, the notebook calls `connect` and
  `closed_trades`, and reads the history of the account logged in to the terminal.
- `SYMBOL` is the symbol whose trades are read when `LIVE` is `True`. When the environment
  variable `MT5_SYMBOL` is set, its value replaces `SYMBOL`. The trading desk also reads
  `MT5_SYMBOL` for its symbol.
- `BEGIN` and `END` set the window, as `datetime` values without a time zone on the clock of the
  trade server.
- `STRATEGIES` is the list of strategies to compare. The list has to hold every strategy in the
  desk's `strategies.toml`, as [Adding a strategy](#adding-a-strategy) describes. The list can also
  hold strategies that the desk no longer has, so that their past trades are compared too.

The notebook is committed without outputs, as
[Configuration and secrets](../../docs/security-design.md#configuration-and-secrets) in the security
design describes.

## Adding a strategy

The `STRATEGIES` list of the notebook has to hold every strategy in the desk's
[`strategies.toml`](../trading-desk/strategies.toml), which holds one TOML table for each strategy.
To add a new strategy to the comparison, follow these steps:

1. Add a TOML table for the strategy to the desk's `strategies.toml`. The desk writes the name of
   the table as the comment of the strategy's opening orders.
2. Add the same name to `STRATEGIES` in the first code cell of the notebook.
3. Run the tests. One test reads `STRATEGIES` from the notebook and checks that the list holds the
   name of every TOML table in the desk's `strategies.toml`. The test fails when a strategy of the
   desk is missing from the list.

When a strategy is removed from the desk's `strategies.toml`, its name can stay in `STRATEGIES`, and
the notebook still compares the past trades of that strategy.

## Setup

Analytics needs Python 3.11 or newer. The tests and the notebook with synthetic trades need no
terminal and no account. Reading the history of a real account needs Windows, a MetaTrader 5
terminal that is logged in to the account, and the `MetaTrader5` package, which is installed on
Windows only.

To set up analytics and open the notebook, run these commands from the repository root:

```powershell
cd signal-pipeline/analytics

python -m venv .venv
.venv\Scripts\pip install -e ".[dev]"

.venv\Scripts\jupyter notebook trade_review.ipynb
```

The `dev` extra installs Jupyter together with the test tools.

## Tests

The tests never connect to a terminal. In place of the `MetaTrader5` module, the tests pass
`FakeHistory`, a small fake that holds a few made-up deals. `FakeHistory` returns these deals from
`history_deals_get`, either for a time window or for one position.

The tests of `closed_trades` check that the function returns only the closed trades of the listed
strategies, and only the trades whose closing deal is inside the window. The made-up deals include
a position opened before the window, a trade of a strategy that is not listed and a position of a
listed strategy that is still open. Another test checks that an empty history gives an empty table
with the four columns `time`, `name`, `price_open` and `profit`.

Three tests cover the clock of the trade server. One test checks that `closed_trades` passes
`begin` and `end` to `history_deals_get` with UTC attached as the time zone. Another test reads two
trades: the trade that closes 30 seconds before `begin` has no row in the table of `closed_trades`,
and the `time` column of the other trade shows its closing time on the clock of the trade server.
A third test checks that a `begin` with a time zone raises a `ValueError`.

The tests of `compare` check the counts and the win rate, the averages, the profit factor and the
drawdown. One of these tests checks the drawdown when the first trade loses. Another test checks
that the rows keep the order of `strategies` and that a strategy without trades still has its row.
The tests of `monthly_profit` check the column for each strategy, the `0` for a strategy without
trades in a month, and the empty table that `monthly_profit` returns without any trades.

The tests of `connect` use a second fake, a terminal that records each call. These tests check
that `connect` calls `initialize` and never `login`, and that `connect` raises `ConnectionError`
when `initialize` returns `False`. One more test reads `STRATEGIES` from the notebook and checks
that the list holds the name of every TOML table in the desk's `strategies.toml`, as
[Adding a strategy](#adding-a-strategy) describes.

To run the tests and the lint, run these commands from this folder:

```powershell
.venv\Scripts\python -m pytest
.venv\Scripts\python -m ruff check .
.venv\Scripts\python -m ruff format --check .
```

`ruff format` leaves out the notebook and the tests, because their code is aligned in columns by
hand. `ruff check` still lints both. [`Test_Pipeline.ps1`](../../scripts/Test_Pipeline.ps1) runs
these checks together with the checks of the other components of the repository. CI runs the same
checks of this folder on pushes to `main` and on pull requests, as
[How CI runs](../../docs/testing.md#how-ci-runs) in Testing and CI describes.
