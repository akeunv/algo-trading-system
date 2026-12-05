import logging
from collections.abc import Callable
from datetime import datetime, timedelta

from signal_service.core.bars import Interval
from signal_service.core.ports import SignalSender
from signal_service.core.signals import Signal

log = logging.getLogger(__name__)


class FreshSignals:
    """Passes a signal on only while its bar is fresh, so no order is placed on an old bar.

    A bar is fresh until one interval has passed since it closed. Bars that a feed fills in after a
    gap are still used for the averages, but their signals stop here.
    """

    def __init__(self, sender: SignalSender, interval: Interval, clock: Callable[[], datetime]):
        self._sender = sender
        self._interval = interval
        self._clock = clock

    def send(self, signal: Signal) -> None:
        age = self._clock() - (signal.bar_time + self._interval.duration)

        if age > self._interval.duration:
            log.warning(
                "Skipped %s %s at %s: the %s UTC bar closed %s ago",
                signal.strategy,
                signal.direction,
                signal.price,
                f"{signal.bar_time:%H:%M}",
                describe(age),
            )
            return

        self._sender.send(signal)


def describe(age: timedelta) -> str:
    seconds = int(age.total_seconds())

    return f"{seconds} s" if seconds < 120 else f"{seconds // 60} min"
