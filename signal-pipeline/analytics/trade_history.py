from collections.abc import Iterable
from datetime import UTC, datetime
from types import ModuleType
from typing import Any

import pandas as pd

COLUMNS = ["time", "name", "price_open", "profit"]

REPORT_COLUMNS = [
    "trades",
    "wins",
    "win_rate",
    "profit",
    "average",
    "average_win",
    "average_loss",
    "profit_factor",
    "max_drawdown",
]


def connect(api: ModuleType) -> None:
    """Attaches to the running terminal, whose history is then read for the account signed in there.

    It does not sign in, so it never changes the account of a terminal that the desk is using.
    """
    if not api.initialize():
        raise ConnectionError(f"MetaTrader 5 initialize failed: {api.last_error()}")


def closed_trades(
    api: ModuleType,
    symbol: str,
    begin: datetime,
    end: datetime,
    strategies: Iterable[str],
) -> pd.DataFrame:
    strategies = set(strategies)
    rows = []

    for deal in api.history_deals_get(_server_time(begin), _server_time(end), group=symbol) or ():
        if deal.entry != api.DEAL_ENTRY_OUT:
            continue

        opening = _opening_deal(api, deal.position_id)

        if opening is not None and opening.comment in strategies:
            rows.append(
                {
                    "time": pd.to_datetime(deal.time, unit="s"),
                    "name": opening.comment,
                    "price_open": opening.price,
                    "profit": deal.profit,
                }
            )

    return pd.DataFrame(rows, columns=COLUMNS).sort_values(["name", "time"], ignore_index=True)


def compare(trades: pd.DataFrame, strategies: Iterable[str]) -> pd.DataFrame:
    rows = {name: _metrics(trades.loc[trades["name"] == name].sort_values("time")["profit"]) for name in strategies}

    return pd.DataFrame.from_dict(rows, orient="index", columns=REPORT_COLUMNS)


def monthly_profit(trades: pd.DataFrame, strategies: Iterable[str]) -> pd.DataFrame:
    strategies = list(strategies)

    if trades.empty:
        return pd.DataFrame(columns=strategies, dtype=float)

    table = trades.assign(month=trades["time"].dt.to_period("M")).pivot_table(
        index="month", columns="name", values="profit", aggfunc="sum", fill_value=0.0
    )

    return table.reindex(columns=strategies, fill_value=0.0)


def _metrics(profit: pd.Series) -> dict[str, float]:
    wins = profit[profit > 0]
    losses = profit[profit < 0]
    equity = profit.cumsum()
    peak = equity.cummax().clip(lower=0)

    return {
        "trades": len(profit),
        "wins": len(wins),
        "win_rate": len(wins) / len(profit) if len(profit) else float("nan"),
        "profit": profit.sum(),
        "average": profit.mean(),
        "average_win": wins.mean(),
        "average_loss": losses.mean(),
        "profit_factor": _profit_factor(wins.sum(), losses.sum()),
        "max_drawdown": (peak - equity).max() if len(profit) else 0.0,
    }


def _profit_factor(gross_win: float, gross_loss: float) -> float:
    if gross_loss < 0:
        return gross_win / -gross_loss

    if gross_win > 0:
        return float("inf")

    return float("nan")


def _server_time(value: datetime) -> datetime:
    """Attaches UTC to a time read on the clock of the trade server, and keeps the clock reading.

    MetaTrader 5 stores a deal time as seconds that treat the reading of the server clock as UTC. The package
    turns a datetime without a time zone into seconds by the time zone of the computer, which moves the window.
    """
    if value.tzinfo is not None:
        raise ValueError("begin and end are times of the trade server and take no time zone")

    return value.replace(tzinfo=UTC)


def _opening_deal(api: ModuleType, position_id: int) -> Any:
    deals = api.history_deals_get(position=position_id) or ()
    openings = [deal for deal in deals if deal.entry == api.DEAL_ENTRY_IN]

    return min(openings, key=lambda deal: deal.time, default=None)
