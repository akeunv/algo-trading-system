"""A candle feed that replays bars from a list or a CSV file, for tests and local checks.

The CSV has the columns open_time, open, high, low, close and volume, with the open time in UTC
ISO 8601, such as 2026-01-05T00:00:00Z. The bars must be in time order and spaced by whole
intervals. A larger step is a stretch with no bars, such as a closed market, and is replayed as it is.
"""

import csv
import time
from collections.abc import Callable, Iterator, Sequence
from datetime import datetime, timedelta
from itertools import pairwise
from pathlib import Path

from signal_service.core.bars import Bar, Interval

COLUMNS = ["open_time", "open", "high", "low", "close", "volume"]


class ReplayFeed:
    """Replays bars as if they were closing now.

    The first `warmup` bars count as already closed and are what `history` returns. The rest come
    from `closed_bars`, one by one. With a speed of 1 the replay waits as long as the bars are apart,
    with 60 it runs sixty times faster, and with 0 it does not wait at all.

    The replay keeps its own time in `clock`: the close of the newest bar it has handed out. The
    freshness check uses it, because the replayed bars are not from today.
    """

    def __init__(
        self,
        bars: Sequence[Bar],
        interval: Interval,
        warmup: int,
        speed: float = 0,
        sleep: Callable[[float], None] = time.sleep,
    ):
        _check_spacing(bars, interval)

        if not 0 <= warmup <= len(bars):
            raise ValueError(f"warmup must be between 0 and {len(bars)}, the number of bars")

        if speed < 0:
            raise ValueError("speed must be zero or positive")

        self.interval = interval
        self._bars = list(bars)
        self._warmup = warmup
        self._speed = speed
        self._sleep = sleep
        self._now = self._bars[warmup - 1].open_time + interval.duration if warmup else None

    @classmethod
    def from_csv(
        cls,
        path: Path,
        interval: Interval,
        warmup: int,
        speed: float = 0,
        sleep: Callable[[float], None] = time.sleep,
    ) -> "ReplayFeed":
        return cls(read_bars(path), interval, warmup, speed, sleep)

    def history(self, count: int) -> list[Bar]:
        return self._bars[max(0, self._warmup - count) : self._warmup]

    def closed_bars(self) -> Iterator[Bar]:
        previous = self._bars[self._warmup - 1] if self._warmup else None

        for bar in self._bars[self._warmup :]:
            if previous and self._speed:
                self._sleep((bar.open_time - previous.open_time).total_seconds() / self._speed)

            self._now = bar.open_time + self.interval.duration
            yield bar
            previous = bar

    def clock(self) -> datetime:
        """The replay's own time: the close of the newest bar handed out so far."""
        if self._now is None:
            raise RuntimeError("The replay has not handed out a bar yet")

        return self._now


def read_bars(path: Path) -> list[Bar]:
    with path.open(newline="", encoding="utf-8") as file:
        rows = csv.reader(file)

        if next(rows, None) != COLUMNS:
            raise ValueError(f"{path.name}: the first line must be {','.join(COLUMNS)}")

        return [_parse(path, number, row) for number, row in enumerate(rows, start=2)]


def write_bars(path: Path, bars: Sequence[Bar]) -> None:
    with path.open("w", newline="", encoding="utf-8") as file:
        rows = csv.writer(file, lineterminator="\r\n")
        rows.writerow(COLUMNS)

        for bar in bars:
            time_text = bar.open_time.strftime("%Y-%m-%dT%H:%M:%SZ")
            rows.writerow([time_text, bar.open, bar.high, bar.low, bar.close, bar.volume])


def _parse(path: Path, number: int, row: list[str]) -> Bar:
    try:
        open_time, *prices = row
        return Bar(datetime.fromisoformat(open_time), *map(float, prices))
    except (TypeError, ValueError) as error:
        raise ValueError(f"{path.name}, line {number}: {error}") from None


def _check_spacing(bars: Sequence[Bar], interval: Interval) -> None:
    for previous, bar in pairwise(bars):
        step = bar.open_time - previous.open_time

        if step <= timedelta(0) or step % interval.duration:
            raise ValueError(
                f"Bar at {bar.open_time.isoformat()} is not a whole number of {interval.value} "
                f"intervals after the one before"
            )
