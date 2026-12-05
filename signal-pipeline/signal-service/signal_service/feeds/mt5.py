"""Candles from a MetaTrader 5 terminal, through the MetaTrader5 package.

The feed sleeps until the next bar has closed, plus a short grace for ticks that reach the terminal
late, and then asks the terminal once for the newest bars. A bar with a newer one after it is closed
for sure. The newest bar counts as closed once its time has passed by the clock, so a minute
without an early tick does not hold it back. Bars that the feed missed while the terminal was away
come back with the next request. A stretch without any trade has no bar in the terminal, so nothing
is made up for it.

The terminal keeps its bars in the server's time zone, which differs from broker to broker and with
daylight saving time. The feed works it out from a fresh tick, or takes it from the settings. The
same ticks show how far the PC clock is from the server, and a warning follows when it drifts.

The package is passed in rather than imported, so this module and its tests run without it.
"""

import logging
import threading
import time
from collections import deque
from collections.abc import Callable, Iterator
from datetime import UTC, datetime
from statistics import median
from typing import Any

from signal_service.core.bars import Bar, Interval

log = logging.getLogger(__name__)

TIMEFRAMES = {
    Interval.M1: "TIMEFRAME_M1",
    Interval.M5: "TIMEFRAME_M5",
    Interval.M15: "TIMEFRAME_M15",
    Interval.M30: "TIMEFRAME_M30",
    Interval.H1: "TIMEFRAME_H1",
    Interval.H4: "TIMEFRAME_H4",
    Interval.D1: "TIMEFRAME_D1",
}

HALF_HOUR = 1800
FRESH_TICK = 60
LARGEST_OFFSET = 14 * 3600
LONGEST_WAIT = 60.0
CLOCK_READINGS = 5
CLOCK_TOLERANCE = 2.0
NOT_FOUND = -4  # RES_E_NOT_FOUND, the error of a request for a symbol that the terminal does not know

Clock = Callable[[], datetime]
Sleep = Callable[[float], None]


def utc_now() -> datetime:
    return datetime.now(UTC)


class Mt5Connection:
    """The one link to the terminal that every MT5 feed in the process shares.

    The package keeps a single connection for the whole process, so the feeds take turns through a
    lock. When a request fails, the connection is opened again, waiting longer after each try.
    """

    def __init__(
        self,
        api: Any,
        path: str | None = None,
        server_utc_offset: float | None = None,
        clock: Clock = utc_now,
        sleep: Sleep = time.sleep,
    ):
        self._api = api
        self._path = path
        self._fixed = server_utc_offset is not None
        self._offset = None if server_utc_offset is None else round(server_utc_offset * 3600)
        self._tick_times: dict[str, int] = {}
        self._clock_errors: deque[float] = deque(maxlen=CLOCK_READINGS)
        self._clock_off = False
        self._clock = clock
        self._sleep = sleep
        self._lock = threading.Lock()
        self._connected = False

    def check_symbol(self, symbol: str) -> None:
        """Stops the start when the terminal does not know the symbol or does not show it, since
        trying again would not change either.
        """
        info = self._request(
            lambda: self._api.symbol_info(symbol),
            f"the symbol {symbol}",
            unknown=f"{symbol} is not known to the terminal",
        )

        if not info.visible:
            raise ValueError(f"{symbol} is not shown in Market Watch of the terminal")

    def rates(self, symbol: str, interval: Interval, count: int) -> Any:
        """The newest `count` bars of the symbol, the forming one included, in server time."""
        timeframe = getattr(self._api, TIMEFRAMES[interval])

        return self._request(lambda: self._api.copy_rates_from_pos(symbol, timeframe, 0, count), f"{symbol} bars")

    def server_offset(self, symbol: str) -> int | None:
        """How many seconds the server clock is ahead of UTC, or None until it is known.

        It is learnt only from a tick seen to arrive, because the last tick of a closed market can
        be hours or days old and would give a wrong answer. Once learnt, it is kept for the times
        when no tick arrives, and it is learnt again whenever one does, as after daylight saving.
        """
        tick = self._request(lambda: self._api.symbol_info_tick(symbol), f"the last {symbol} tick")
        previous = self._tick_times.get(symbol)
        self._tick_times[symbol] = tick.time

        if previous is None or tick.time == previous:
            return self._offset

        gap = tick.time_msc / 1000 - self._clock().timestamp()
        offset = round(gap / HALF_HOUR) * HALF_HOUR

        if not self._fixed and abs(gap - offset) <= FRESH_TICK and abs(offset) <= LARGEST_OFFSET:
            self._offset = offset

        if self._offset is not None:
            self._check_the_clock(gap - self._offset)

        return self._offset

    def _check_the_clock(self, error: float) -> None:
        """Warns when the PC clock and the server clock drift apart, since closes are judged by it.

        A tick may have reached the terminal a moment before it is read, so one reading is rough.
        The middle of the last few readings is what counts.
        """
        self._clock_errors.append(error)

        if len(self._clock_errors) < CLOCK_READINGS:
            return

        middle = median(self._clock_errors)
        off = abs(middle) > CLOCK_TOLERANCE

        if off and not self._clock_off:
            side = "behind" if middle > 0 else "ahead of"
            log.warning("The PC clock is %.1f s %s the server; check the Windows time sync", abs(middle), side)
        elif self._clock_off and not off:
            log.info("The PC clock agrees with the server again")

        self._clock_off = off

    def _request(self, call: Callable[[], Any], what: str, unknown: str | None = None) -> Any:
        """The result of a call to the terminal, connecting again until there is one.

        With `unknown`, a symbol that the terminal does not know raises that message instead.
        """
        with self._lock:
            wait = 1.0

            while True:
                if not self._connected:
                    self._connect()

                result = call()

                if result is not None:
                    return result

                error = self._api.last_error()

                if unknown and error[0] == NOT_FOUND:
                    raise ValueError(unknown)

                log.warning("Could not read %s: %s; connecting again in %.0f s", what, error, wait)
                self._api.shutdown()
                self._connected = False
                self._sleep(wait)
                wait = min(wait * 2, LONGEST_WAIT)

    def _connect(self) -> None:
        wait = 1.0

        while not (self._api.initialize(path=self._path) if self._path else self._api.initialize()):
            log.warning("Could not reach the terminal: %s; trying again in %.0f s", self._api.last_error(), wait)
            self._sleep(wait)
            wait = min(wait * 2, LONGEST_WAIT)

        self._connected = True


class Mt5Feed:
    """The closed bars of one symbol at one interval.

    Each request asks for `lookback` bars: the most that a strategy of this feed needs, plus one for
    the bar that is still forming. That is enough to fill the bar window again after any break, and
    bars older than that could only give signals that are too late to send.
    """

    def __init__(
        self,
        connection: Mt5Connection,
        symbol: str,
        interval: Interval,
        lookback: int,
        grace: float = 2.0,
        clock: Clock = utc_now,
        sleep: Sleep = time.sleep,
    ):
        self.interval = interval
        self._connection = connection
        self._symbol = symbol
        self._lookback = lookback
        self._grace = grace
        self._clock = clock
        self._sleep = sleep
        self._seconds = int(interval.duration.total_seconds())
        self._last: datetime | None = None

    def history(self, count: int) -> list[Bar]:
        self._connection.check_symbol(self._symbol)
        bars = self._closed()[-count:] if count else []

        if bars:
            self._last = bars[-1].open_time

        return bars

    def closed_bars(self) -> Iterator[Bar]:
        if self._last is None:
            already = self._closed()
            self._last = already[-1].open_time if already else None

        while True:
            self._sleep_until_the_next_close()
            closed = self._closed()
            new = [bar for bar in closed if self._last is None or bar.open_time > self._last]

            if new and self._missed_some(closed, new[0]):
                log.warning(
                    "Some %s %s bars before %s UTC were missed", self._symbol, self.interval.value, _time(new[0])
                )

            for bar in new:
                self._last = bar.open_time
                yield bar

    def _missed_some(self, closed: list[Bar], first_new: Bar) -> bool:
        """Whether the break was longer than one request reaches back, so older bars stayed out."""
        return (
            self._last is not None
            and first_new is closed[0]
            and len(closed) >= self._lookback - 1
            and first_new.open_time - self._last > self.interval.duration
        )

    def _closed(self) -> list[Bar]:
        """The closed bars among the newest ones, oldest first, in UTC.

        A bar with a newer one after it in the terminal is closed for sure: the server has moved on.
        Only the newest bar is judged by the clock, so a quiet market does not hold its close back.
        The clock is read after the request, which may have waited for the terminal to come back.
        """
        offset = self._offset()
        rates = list(self._connection.rates(self._symbol, self.interval, self._lookback))
        server_now = self._clock().timestamp() + offset
        newest_closed = bool(rates) and rates[-1]["time"] + self._seconds <= server_now
        closed = rates if newest_closed else rates[:-1]

        return [_bar(rate, offset) for rate in closed]

    def _sleep_until_the_next_close(self) -> None:
        server_now = self._clock().timestamp() + self._offset()
        next_close = server_now - server_now % self._seconds + self._seconds

        self._sleep(next_close + self._grace - server_now)

    def _offset(self) -> int:
        """The server offset, waiting for ticks to arrive when it is not known yet."""
        offset = self._connection.server_offset(self._symbol)
        tries = 0

        while offset is None:
            if tries == 1:
                log.info("Waiting for %s ticks to learn the server time", self._symbol)

            self._sleep(1.0)
            offset = self._connection.server_offset(self._symbol)
            tries += 1

        return offset


def _bar(rate: Any, offset: int) -> Bar:
    return Bar(
        datetime.fromtimestamp(int(rate["time"]) - offset, UTC),
        float(rate["open"]),
        float(rate["high"]),
        float(rate["low"]),
        float(rate["close"]),
        float(rate["tick_volume"]),
    )


def _time(bar: Bar) -> str:
    return f"{bar.open_time:%H:%M}"
