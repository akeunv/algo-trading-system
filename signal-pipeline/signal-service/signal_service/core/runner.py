import logging
import time
from collections.abc import Callable, Sequence

from signal_service.core.bars import Bar
from signal_service.core.ports import CandleFeed, SignalSender, Strategy
from signal_service.core.signals import Signal
from signal_service.core.window import BarWindow

log = logging.getLogger(__name__)

SLOW_SHARE = 0.1


class Runner:
    """Passes each closed bar of one feed to the strategies, and their signals to the sender.

    A strategy is asked only once the window holds the bars it needs, so it always gets exactly
    that many. A strategy that fails on a bar is logged and skipped, and the others carry on.

    The strategies of one runner take turns, so a slow one delays the rest. When a bar takes more
    than a tenth of the interval, the runner says so and names the slowest strategy.
    """

    def __init__(
        self,
        feed: CandleFeed,
        strategies: Sequence[Strategy],
        sender: SignalSender,
        timer: Callable[[], float] = time.perf_counter,
    ):
        if not strategies:
            raise ValueError("A runner needs at least one strategy")

        self._feed = feed
        self._strategies = list(strategies)
        self._sender = sender
        self._timer = timer
        self._window = BarWindow(max(strategy.bars_needed for strategy in strategies))

    def run(self) -> None:
        for bar in self._feed.history(self._window.size):
            self._window.add(bar)

        for strategy in self._strategies:
            if len(self._window) < strategy.bars_needed:
                log.info("%s waits for %d bars, %d available", strategy.name, strategy.bars_needed, len(self._window))

        for bar in self._feed.closed_bars():
            if self._window.add(bar):
                self._decide_all(bar)

    def _decide_all(self, bar: Bar) -> None:
        times = {}

        for strategy in self._strategies:
            start = self._timer()
            self._decide(strategy, bar)
            times[strategy.name] = self._timer() - start

        total = sum(times.values())
        interval = self._feed.interval

        if total > interval.duration.total_seconds() * SLOW_SHARE:
            slowest = max(times, key=times.__getitem__)
            log.warning(
                "Took %.1f s on the %s UTC bar, over a tenth of the %s interval; slowest %s %.1f s",
                total,
                f"{bar.open_time:%H:%M}",
                interval.value,
                slowest,
                times[slowest],
            )

    def _decide(self, strategy: Strategy, bar: Bar) -> None:
        bars = self._window.latest(strategy.bars_needed)

        if bars is None:
            return

        try:
            direction = strategy.decide(bars)
        except Exception:
            log.exception("%s failed on the %s UTC bar", strategy.name, f"{bar.open_time:%H:%M}")
            return

        if direction:
            self._sender.send(Signal(strategy.name, direction, bar.close, bar.open_time))
