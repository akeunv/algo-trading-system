"""A stand-in for the MetaTrader5 package and the passing of time, for the MT5 feed tests.

The terminal serves the given bars by the clock: a bar shows up once its open time has come, the
way a terminal shows the forming bar. Times go in and out in server time, two hours ahead of UTC.
"""

from datetime import timedelta
from types import SimpleNamespace

SERVER_OFFSET = 7200


class FakeClock:
    """The time now, which moves only when the code under test sleeps."""

    def __init__(self, now, until):
        self.now    = now
        self._until = until

    def __call__(self):
        return self.now

    def sleep(self, seconds):
        self.now += timedelta(seconds=seconds)

        if self.now > self._until:
            raise TimeoutError("The test ran past its data")


class FakeTerminal:
    TIMEFRAME_M1    = 1
    TIMEFRAME_M5    = 5
    TIMEFRAME_M15   = 15
    TIMEFRAME_M30   = 30
    TIMEFRAME_H1    = 16385
    TIMEFRAME_H4    = 16388
    TIMEFRAME_D1    = 16408

    def __init__(
        self, bars, clock, failures=(), visible=True, known=True, first_tick_delay=0, quiet_until=None, refusals=0,
    ):
        """
        failures:           numbers of the bar requests that come back empty, like a lost terminal
        known:              whether the terminal knows the symbol at all
        first_tick_delay:   seconds after its open time before a bar shows, like a late first tick
        quiet_until:        until then the last tick stays a day old, like a closed market
        refusals:           how many times the terminal refuses a connection at first
        """
        self.calls          = 0
        self.connects       = 0
        self._bars          = bars
        self._clock         = clock
        self._failures      = set(failures)
        self._visible       = visible
        self._known         = known
        self._error         = (-10001, "IPC send failed")
        self._delay        = timedelta(seconds=first_tick_delay)
        self._quiet_until   = quiet_until
        self._refusals      = refusals

    def initialize(self, path=None):
        self.connects += 1
        return self.connects > self._refusals

    def shutdown(self):
        pass

    def last_error(self):
        return self._error

    def symbol_info(self, symbol):
        """Like the terminal: None with `Not found` for a symbol it does not know."""
        if not self._known:
            self._error = (-4, "Terminal: Not found")
            return None

        return SimpleNamespace(visible=self._visible)

    def symbol_info_tick(self, symbol):
        now = self._clock()

        if self._quiet_until and now < self._quiet_until:
            now = self._quiet_until - timedelta(days=1)

        seconds = now.timestamp() + SERVER_OFFSET

        return SimpleNamespace(time=int(seconds), time_msc=int(seconds * 1000))

    def copy_rates_from_pos(self, symbol, timeframe, start, count):
        self.calls += 1

        if self.calls in self._failures:
            return None

        shown = [bar for bar in self._bars if bar.open_time + self._delay <= self._clock()]

        return [rate(bar) for bar in shown[max(0, len(shown) - count) :]]


def rate(bar):
    return {
        "time":         int(bar.open_time.timestamp()) + SERVER_OFFSET,
        "open":         bar.open,
        "high":         bar.high,
        "low":          bar.low,
        "close":        bar.close,
        "tick_volume":  bar.volume,
    }
