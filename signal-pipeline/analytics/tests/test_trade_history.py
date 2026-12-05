import ast
import json
import tomllib
from collections import namedtuple
from datetime import UTC, datetime
from pathlib import Path

import pandas as pd
import pytest

import trade_history

Deal = namedtuple("Deal", ["time", "entry", "position_id", "comment", "price", "profit"])

IN, OUT     = 0, 1
T0          = int(datetime(2026, 9, 7, tzinfo=UTC).timestamp())
DESK_TABLE  = Path(__file__).parents[2] / "trading-desk" / "strategies.toml"
NOTEBOOK    = Path(__file__).parents[1] / "trade_review.ipynb"


class FakeHistory:
    DEAL_ENTRY_IN   = IN
    DEAL_ENTRY_OUT  = OUT

    def __init__(self, deals):
        self.deals      = deals
        self.windows    = []

    def history_deals_get(self, begin=None, end=None, group=None, position=None):
        if position is not None:
            return tuple(d for d in self.deals if d.position_id == position)

        self.windows.append((begin, end, group))
        return tuple(d for d in self.deals if begin.timestamp() <= d.time <= end.timestamp())


def window():
    return datetime(2026, 9, 7), datetime(2026, 9, 12)


def utc_window():
    return tuple(time.replace(tzinfo=UTC) for time in window())


def notebook_strategies():
    cells = json.loads(NOTEBOOK.read_text(encoding="utf-8"))["cells"]

    for cell in cells:
        if cell["cell_type"] != "code":
            continue

        for node in ast.parse("".join(cell["source"])).body:
            if isinstance(node, ast.Assign) and any(getattr(t, "id", None) == "STRATEGIES" for t in node.targets):
                return ast.literal_eval(node.value)

    raise AssertionError("The notebook assigns no STRATEGIES list")


def test_notebook_lists_every_desk_strategy():
    with DESK_TABLE.open("rb") as file:
        desk = tomllib.load(file)

    assert set(desk) <= set(notebook_strategies())


def test_lists_closed_trades_of_the_listed_strategies_in_the_window():
    api = FakeHistory(
        [
            Deal(T0 - 86400,    IN,     1,  "BOH",          2000.0, 0.0),
            Deal(T0 + 3600,     OUT,    1,  "",             2010.0, 26.0),
            Deal(T0 + 7200,     IN,     2,  "MALC",         2005.0, 0.0),
            Deal(T0 + 9000,     OUT,    2,  "[sl 1995.0]",  1995.0, -20.0),
            Deal(T0 + 7300,     IN,     3,  "GRID",         2005.0, 0.0),
            Deal(T0 + 9100,     OUT,    3,  "",             2015.0, 1.0),
            Deal(T0 + 9200,     IN,     4,  "STS",          2005.0, 0.0),
        ]
    )

    trades = trade_history.closed_trades(api, "XAUUSD", *window(), ["BOH", "MALC", "STS"])

    assert api.windows == [(*utc_window(), "XAUUSD")]
    assert trades.to_dict("records") == [
        {
            "time":         pd.to_datetime(T0 + 3600, unit="s"),
            "name":         "BOH",
            "price_open":   2000.0,
            "profit":       26.0,
        },
        {
            "time":         pd.to_datetime(T0 + 9000, unit="s"),
            "name":         "MALC",
            "price_open":   2005.0,
            "profit":       -20.0,
        },
    ]


def test_reads_the_window_and_the_deal_times_on_the_clock_of_the_trade_server():
    api = FakeHistory(
        [
            Deal(T0 - 90,   IN,     1,  "BOH",  2000.0, 0.0),
            Deal(T0 - 30,   OUT,    1,  "",     2001.0, 1.0),
            Deal(T0,        IN,     2,  "BOH",  2000.0, 0.0),
            Deal(T0 + 30,   OUT,    2,  "",     2002.0, 2.0),
        ]
    )

    trades = trade_history.closed_trades(api, "XAUUSD", *window(), ["BOH"])

    assert trades["time"].tolist() == [pd.Timestamp("2026-09-07 00:00:30")]


def test_rejects_a_window_with_a_time_zone():
    with pytest.raises(ValueError, match="no time zone"):
        trade_history.closed_trades(FakeHistory([]), "XAUUSD", *utc_window(), ["BOH"])


def test_empty_history_gives_empty_table():
    trades = trade_history.closed_trades(FakeHistory([]), "XAUUSD", *window(), ["BOH"])

    assert trades.empty
    assert list(trades.columns) == trade_history.COLUMNS


def trades_of(*rows):
    return pd.DataFrame(
        [(pd.Timestamp(time), name, 1.0, profit) for time, name, profit in rows],
        columns=trade_history.COLUMNS,
    )


def test_compare_counts_profit_and_win_rate_per_strategy():
    trades = trades_of(
        ("2026-01-01",  "BOH",  10.0),
        ("2026-01-02",  "BOH",  -4.0),
        ("2026-01-03",  "MALC", 3.0),
    )

    report  = trade_history.compare(trades, ["BOH", "MALC"])
    columns = ["trades", "wins", "win_rate", "profit"]

    assert report.loc["BOH",    columns].tolist() == [2, 1, 0.5, 6.0]
    assert report.loc["MALC",   columns].tolist() == [1, 1, 1.0, 3.0]


def test_compare_measures_averages_profit_factor_and_drawdown():
    trades = trades_of(
        ("2026-01-01",  "BOH",  10.0),
        ("2026-01-02",  "BOH",  -6.0),
        ("2026-01-03",  "BOH",  -2.0),
        ("2026-01-04",  "BOH",  4.0),
    )

    row = trade_history.compare(trades, ["BOH"]).loc["BOH"]

    assert (row["average"], row["average_win"], row["average_loss"]) == (1.5, 7.0, -4.0)
    assert row["profit_factor"] == 14.0 / 8.0
    assert row["max_drawdown"]  == 8.0


def test_drawdown_counts_losses_from_the_start():
    trades = trades_of(
        ("2026-01-01",  "BOH",  -5.0),
        ("2026-01-02",  "BOH",  2.0),
    )

    assert trade_history.compare(trades, ["BOH"]).loc["BOH", "max_drawdown"] == 5.0


def test_compare_keeps_requested_order_and_strategies_without_trades():
    trades = trades_of(
        ("2026-01-01",  "BOH",  1.0),
        ("2026-01-02",  "STS",  2.0),
    )

    report = trade_history.compare(trades, ["MALC", "BOH"])

    assert report.index.tolist()        == ["MALC", "BOH"]
    assert report.loc["MALC", "trades"] == 0
    assert report.columns.tolist()      == trade_history.REPORT_COLUMNS


def test_monthly_profit_has_one_column_per_strategy():
    trades = trades_of(
        ("2026-01-05",  "BOH",  1.0),
        ("2026-01-20",  "BOH",  2.0),
        ("2026-02-01",  "MALC", -1.0),
    )

    table = trade_history.monthly_profit(trades, ["BOH", "MALC", "STS"])

    assert table.columns.tolist()                        == ["BOH", "MALC", "STS"]
    assert table.loc[pd.Period("2026-01", "M")].tolist() == [3.0, 0.0, 0.0]
    assert table.loc[pd.Period("2026-02", "M")].tolist() == [0.0, -1.0, 0.0]


def test_monthly_profit_of_no_trades_is_empty():
    table = trade_history.monthly_profit(pd.DataFrame(columns=trade_history.COLUMNS), ["BOH"])

    assert table.empty
    assert table.columns.tolist() == ["BOH"]


class FakeTerminal:
    def __init__(self, starts):
        self.starts = starts
        self.calls  = []

    def initialize(self):
        self.calls.append("initialize")
        return self.starts

    def login(self, *args, **kwargs):
        self.calls.append("login")
        return True

    def last_error(self):
        return (-10003, "IPC initialize failed")


def test_connect_attaches_to_the_terminal_without_signing_in():
    terminal = FakeTerminal(starts=True)

    trade_history.connect(terminal)

    assert terminal.calls == ["initialize"]


def test_connect_reports_a_terminal_that_does_not_start():
    terminal = FakeTerminal(starts=False)

    with pytest.raises(ConnectionError, match="initialize failed"):
        trade_history.connect(terminal)
