from collections.abc import Sequence
from dataclasses import dataclass
from statistics import fmean
from typing import ClassVar

from signal_service.core.bars import Bar
from signal_service.core.signals import Direction


@dataclass(frozen=True)
class MovingAverageLineCross:
    """Buys when the fast simple moving average of the close crosses above the slow one, and sells
    when it crosses below.

    A cross needs the averages of the bar before as well, so the strategy looks at one bar more
    than the slow average.
    """

    kind: ClassVar[str] = "MALC"

    name: str
    fast: int
    slow: int

    def __post_init__(self) -> None:
        if not 0 < self.fast < self.slow:
            raise ValueError(f"{self.name}: fast must be positive and shorter than slow")

    @property
    def bars_needed(self) -> int:
        return self.slow + 1

    def decide(self, bars: Sequence[Bar]) -> Direction | None:
        closes = [bar.close for bar in bars]
        fast_before, fast_now = _averages(closes, self.fast)
        slow_before, slow_now = _averages(closes, self.slow)

        if fast_before <= slow_before and fast_now > slow_now:
            return Direction.BUY

        if fast_before >= slow_before and fast_now < slow_now:
            return Direction.SELL

        return None


def _averages(closes: list[float], length: int) -> tuple[float, float]:
    """The average of the last `length` closes, for the bar before and for the newest bar."""
    return fmean(closes[-length - 1 : -1]), fmean(closes[-length:])
