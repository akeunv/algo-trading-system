"""Reads strategies.toml: the strategies the service runs, with the interval and inputs of each.

The table is committed with the code. Settings that differ from machine to machine are in
settings.py instead.
"""

import tomllib
from dataclasses import dataclass
from pathlib import Path

from signal_service.core.bars import Interval
from signal_service.core.ports import Strategy
from signal_service.strategies import create

STRATEGIES_PATH = Path(__file__).resolve().parents[1] / "strategies.toml"

STRATEGY_KEYS = {"kind", "interval", "inputs"}


@dataclass(frozen=True)
class StrategySetting:
    """One table of strategies.toml: the strategy made with its inputs, and the interval it runs on."""

    strategy: Strategy
    interval: Interval


def load_strategies(path: Path = STRATEGIES_PATH) -> dict[str, StrategySetting]:
    with path.open("rb") as file:
        table = tomllib.load(file)

    if not table:
        raise ValueError(f"{path.name}: no strategies are listed")

    try:
        return {name: _setting(name, row) for name, row in table.items()}
    except (KeyError, ValueError) as error:
        raise ValueError(f"{path.name}: {error.args[0]}") from None


def _setting(name: str, row: object) -> StrategySetting:
    if not isinstance(row, dict):
        raise ValueError(f"{name}: the entry must be a table")

    if unknown := sorted(set(row) - STRATEGY_KEYS):
        raise ValueError(f"{name}: unknown keys {', '.join(unknown)}")

    if "kind" not in row:
        raise ValueError(f"{name}: a kind is needed, the plugin to run")

    if row.get("interval") not in {item.value for item in Interval}:
        raise ValueError(f"{name}: an interval is needed, one of {', '.join(item.value for item in Interval)}")

    inputs = row.get("inputs", {})

    if not isinstance(inputs, dict):
        raise ValueError(f"{name}: inputs must be a table")

    return StrategySetting(create(row["kind"], name, **inputs), Interval(row["interval"]))
