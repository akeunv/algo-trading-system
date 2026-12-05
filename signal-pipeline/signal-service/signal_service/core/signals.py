from dataclasses import dataclass
from datetime import datetime, timedelta
from enum import StrEnum


class Direction(StrEnum):
    """What a signal asks the trading desk to do. The values are the ones the desk accepts."""

    BUY = "BUY"
    SELL = "SELL"
    CLOSE = "CLOSE"
    CLOSE_BUY = "CLOSE_BUY"
    CLOSE_SELL = "CLOSE_SELL"
    PARTIAL_BUY = "PARTIAL_BUY"


@dataclass(frozen=True)
class Signal:
    """The decision of one strategy on one closed bar, priced at the close of that bar."""

    strategy: str
    direction: Direction
    price: float
    bar_time: datetime

    def __post_init__(self) -> None:
        if self.bar_time.utcoffset() != timedelta(0):
            raise ValueError(f"Signal bar time must be in UTC: {self.bar_time.isoformat()}")
