from collections import deque

from signal_service.core.bars import Bar


class BarWindow:
    """The newest closed bars, oldest first, up to `size` of them."""

    def __init__(self, size: int):
        if size < 1:
            raise ValueError("A bar window needs room for at least one bar")

        self.size = size
        self._bars: deque[Bar] = deque(maxlen=size)

    def __len__(self) -> int:
        return len(self._bars)

    def add(self, bar: Bar) -> bool:
        """Keeps a bar that is newer than the last one. An older or repeated bar is left out."""
        if self._bars and bar.open_time <= self._bars[-1].open_time:
            return False

        self._bars.append(bar)
        return True

    def latest(self, count: int) -> list[Bar] | None:
        """The newest `count` bars, oldest first, or None while fewer than that have arrived."""
        if count > len(self._bars):
            return None

        return list(self._bars)[len(self._bars) - count :]
