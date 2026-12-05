"""The three places where the core meets the code around it.

Adapters provide the candle feeds and the signal senders, and the plugins provide the strategies.
"""

from collections.abc import Iterator, Sequence
from typing import Protocol

from signal_service.core.bars import Bar, Interval
from signal_service.core.signals import Direction, Signal


class CandleFeed(Protocol):
    """Where the candles come from. Each feed provides one symbol at one interval."""

    interval: Interval

    def history(self, count: int) -> list[Bar]:
        """The last `count` closed bars, oldest first."""
        ...

    def closed_bars(self) -> Iterator[Bar]:
        """Each bar as it closes from now on, oldest first. Waits while the next bar is still open."""
        ...


class Strategy(Protocol):
    """A trading idea that looks at closed bars and may decide on a direction."""

    name: str
    bars_needed: int

    def decide(self, bars: Sequence[Bar]) -> Direction | None:
        """The direction for the newest bar, or None.

        `bars` are the newest closed bars, oldest first, and there are always exactly `bars_needed`
        of them. The runner does not call this until that many bars have closed.
        """
        ...


class SignalSender(Protocol):
    """Where the signals go."""

    def send(self, signal: Signal) -> None: ...
