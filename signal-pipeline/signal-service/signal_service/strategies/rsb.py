from collections.abc import Sequence
from dataclasses import dataclass
from statistics import fmean
from typing import ClassVar

from signal_service.core.bars import Bar
from signal_service.core.signals import Direction


@dataclass(frozen=True)
class RsiBuy:
    """Buys when the RSI of the close rises back above the oversold level, and closes the buy when
    it falls below that level again or rises above the overbought level.

    The RSI uses Wilder's smoothing, where each value builds on the one before. The strategy starts
    the smoothing from a simple average over the first `length` changes and then runs it over
    `warmup` more candles, so the result comes closer to that of a chart with a long history as
    `warmup` grows.
    """

    kind: ClassVar[str] = "RSB"

    name: str
    length: int
    oversold: float
    overbought: float
    warmup: int

    def __post_init__(self) -> None:
        if self.length < 1 or self.warmup < 1:
            raise ValueError(f"{self.name}: length and warmup must be positive")

        if not 0 < self.oversold < self.overbought < 100:
            raise ValueError(f"{self.name}: oversold must be below overbought, both between 0 and 100")

    @property
    def bars_needed(self) -> int:
        return self.length + self.warmup + 1

    def decide(self, bars: Sequence[Bar]) -> Direction | None:
        rsi_before, rsi_now = _rsi(bars, self.length)

        if rsi_before < self.oversold < rsi_now:
            return Direction.BUY

        if rsi_now < self.oversold < rsi_before or rsi_before <= self.overbought < rsi_now:
            return Direction.CLOSE_BUY

        return None


def _rsi(bars: Sequence[Bar], length: int) -> tuple[float, float]:
    """The RSI of the close for the bar before and for the newest bar."""
    changes = [after.close - before.close for before, after in zip(bars, bars[1:], strict=False)]
    gain = fmean(max(change, 0.0) for change in changes[:length])
    loss = fmean(max(-change, 0.0) for change in changes[:length])
    values = [_strength(gain, loss)]

    for change in changes[length:]:
        gain = (gain * (length - 1) + max(change, 0.0)) / length
        loss = (loss * (length - 1) + max(-change, 0.0)) / length
        values.append(_strength(gain, loss))

    return values[-2], values[-1]


def _strength(gain: float, loss: float) -> float:
    """The RSI from the average gain and loss, 100 when there was no loss and 0 when no gain."""
    if loss == 0:
        return 100.0

    if gain == 0:
        return 0.0

    return 100 - 100 / (1 + gain / loss)
