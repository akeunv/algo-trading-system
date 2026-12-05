from dataclasses import dataclass
from datetime import datetime, timedelta
from enum import Enum

_UNITS = {"m": "minutes", "h": "hours", "d": "days"}


class Interval(Enum):
    """The length of a candle, written the way a strategy setting names it."""

    M1 = "1m"
    M5 = "5m"
    M15 = "15m"
    M30 = "30m"
    H1 = "1h"
    H4 = "4h"
    D1 = "1d"

    @property
    def duration(self) -> timedelta:
        amount, unit = int(self.value[:-1]), self.value[-1]
        return timedelta(**{_UNITS[unit]: amount})


@dataclass(frozen=True)
class Bar:
    """One candle. The open time is in UTC, whatever clock the feed uses."""

    open_time: datetime
    open: float
    high: float
    low: float
    close: float
    volume: float = 0.0

    def __post_init__(self) -> None:
        if self.open_time.utcoffset() != timedelta(0):
            raise ValueError(f"Bar time must be in UTC: {self.open_time.isoformat()}")

        if not self.low <= min(self.open, self.close) <= max(self.open, self.close) <= self.high:
            raise ValueError(f"Bar prices are out of order at {self.open_time.isoformat()}")
