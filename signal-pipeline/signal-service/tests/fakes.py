"""Stand-ins for the ports, so the core can be tested without a terminal, a network or a desk."""

from signal_service.core.bars import Interval


class RecordingSender:
    """Keeps every signal it is given."""

    def __init__(self):
        self.sent = []

    def send(self, signal):
        self.sent.append(signal)


class ListFeed:
    """Serves `history` as the closed bars so far, then `stream` one by one."""

    def __init__(self, history, stream, interval=Interval.M1):
        self.interval   = interval
        self._history   = list(history)
        self._stream    = list(stream)

    def history(self, count):
        return self._history[-count:] if count else []

    def closed_bars(self):
        yield from self._stream


class ScriptedStrategy:
    """Answers from a table of bar times, and keeps the bars of every call."""

    def __init__(self, name, bars_needed, answers=None, fails_at=None):
        self.name           = name
        self.bars_needed    = bars_needed
        self.calls          = []
        self._answers       = answers or {}
        self._fails_at      = fails_at

    def decide(self, bars):
        self.calls.append(list(bars))

        if bars[-1].open_time == self._fails_at:
            raise RuntimeError("broken on purpose")

        return self._answers.get(bars[-1].open_time)
