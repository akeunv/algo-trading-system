import tomllib
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from trading_desk.broker import Side

DEFAULT_PATH = Path(__file__).resolve().parents[1] / "strategies.toml"

CLOSE_SIGNALS = frozenset({"CLOSE", "CLOSE_BUY", "CLOSE_SELL", "PARTIAL_BUY"})

# A misspelt key would otherwise be skipped and its default used, such as no stop loss.
KEYS = frozenset({"volume", "sides", "take_profits", "stop_loss", "closes"})


@dataclass(frozen=True)
class Strategy:
    name: str
    volume: float
    sides: frozenset[Side]
    take_profits: tuple[float, ...]
    stop_loss: float
    closes: frozenset[str]

    @property
    def reverses(self) -> bool:
        return len(self.sides) == 2


def load_strategies(path: Path = DEFAULT_PATH) -> dict[str, Strategy]:
    with path.open("rb") as file:
        table = tomllib.load(file)

    return {name: _parse(name, row) for name, row in table.items()}


def _parse(name: str, row: dict[str, Any]) -> Strategy:
    if unknown := sorted(set(row) - KEYS):
        raise ValueError(f"Strategy {name} has unknown keys: {', '.join(unknown)}")

    strategy = Strategy(
        name=name,
        volume=float(row["volume"]),
        sides=frozenset(Side(side) for side in row["sides"]),
        take_profits=tuple(float(percent) for percent in row.get("take_profits", [0.0])),
        stop_loss=float(row.get("stop_loss", 0.0)),
        closes=frozenset(row.get("closes", [])),
    )

    if strategy.volume <= 0 or not strategy.sides or not strategy.take_profits:
        raise ValueError(f"Strategy {name} needs a positive volume, a side and at least one take profit entry")

    if not strategy.closes <= CLOSE_SIGNALS:
        raise ValueError(f"Strategy {name} has unknown close signals: {sorted(strategy.closes - CLOSE_SIGNALS)}")

    return strategy
