"""Synthetic bars, made from a formula and not from any market data.

The close follows a sine wave around a base price, so the moving averages of a strategy cross at
places that the test can work out in advance. Running this file writes the sample that the repository
keeps for the replay feed:

    python tests/synthetic.py
"""

import math
from datetime import UTC, datetime
from pathlib import Path

from signal_service.core.bars import Bar, Interval
from signal_service.feeds.replay import write_bars

START   = datetime(2026, 1, 5, tzinfo=UTC)
SAMPLE  = Path(__file__).resolve().parents[1] / "samples" / "synthetic-sine-1m.csv"


def sine_bars(count, start=START, interval=Interval.M1, base=2000.0, amplitude=5.0, period=40, wick=0.3):
    """`count` bars whose close goes once up and down every `period` bars."""
    bars, previous = [], base

    for i in range(count):
        close = round(base + amplitude * math.sin(2 * math.pi * i / period), 2)
        high  = round(max(previous, close) + wick, 2)
        low   = round(min(previous, close) - wick, 2)

        bars.append(Bar(start + i * interval.duration, previous, high, low, close, volume=10.0))
        previous = close

    return bars


def bars_from_closes(closes, start=START, interval=Interval.M1):
    """One bar for each close, opening at the close before, with no wicks."""
    bars, previous = [], closes[0]

    for i, close in enumerate(closes):
        bars.append(Bar(start + i * interval.duration, previous, max(previous, close), min(previous, close), close))
        previous = close

    return bars


def without(bars, positions):
    """The same bars with some of them left out, like a closed market or lost bars."""
    left_out = set(positions)

    return [bar for i, bar in enumerate(bars) if i not in left_out]


def sample_bars():
    return sine_bars(200)


if __name__ == "__main__":
    SAMPLE.parent.mkdir(exist_ok=True)
    write_bars(SAMPLE, sample_bars())
    print(f"Wrote {SAMPLE}")
