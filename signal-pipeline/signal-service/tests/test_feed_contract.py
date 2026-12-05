"""The promises that every candle feed keeps, checked against each feed in the same way.

Each entry in FEEDS builds a feed that serves the given bars, with the first `warmup` of them
already closed. With `interrupted`, the feed loses its source for a while on the way. A new feed
joins these tests by adding an entry.
"""

from datetime import timedelta
from itertools import islice

import pytest

from fake_bybit import FakeBybit, FakeTime
from fake_mt5 import FakeClock, FakeTerminal
from signal_service.core.bars import Interval
from signal_service.feeds.bybit import BybitFeed
from signal_service.feeds.mt5 import Mt5Connection, Mt5Feed
from signal_service.feeds.replay import ReplayFeed
from synthetic import sine_bars, without


def replay_feed(bars, warmup, interrupted=False):
    """A replay reads a list, so it has nothing to lose on the way."""
    return ReplayFeed(bars, Interval.M1, warmup)


def mt5_feed(bars, warmup, interrupted=False):
    """A terminal that has just shown the bar after the warm-up, and drops three requests if asked."""
    start       = bars[warmup - 1].open_time + timedelta(minutes=1, seconds=1)
    clock       = FakeClock(start, until=bars[-1].open_time + timedelta(hours=1))
    terminal    = FakeTerminal(bars, clock, failures={3, 4, 5} if interrupted else ())
    connection  = Mt5Connection(terminal, clock=clock, sleep=clock.sleep)

    return Mt5Feed(connection, "GOLD#", Interval.M1, lookback=len(bars) + 1, clock=clock, sleep=clock.sleep)


def bybit_feed(bars, warmup, interrupted=False):
    """Bybit right after the warm-up, losing the WebSocket for three minutes if asked."""
    start   = bars[warmup - 1].open_time + timedelta(minutes=1, seconds=1)
    clock   = FakeTime(start, until=bars[-1].open_time + timedelta(hours=1))
    bybit   = FakeBybit(bars, clock, drop_after=3 if interrupted else None)

    return BybitFeed(
        "BTCUSDT", Interval.M1, lookback=len(bars) + 1,
        get=bybit.get, connect=bybit.connect, sleep=clock.sleep, monotonic=clock.monotonic,
    )


FEEDS = {
    "replay":   replay_feed,
    "mt5":      mt5_feed,
    "bybit":    bybit_feed,
}

BARS    = sine_bars(60)
GAPPED  = without(BARS, range(20, 25))


@pytest.fixture(params=FEEDS)
def make_feed(request):
    return FEEDS[request.param]


def test_history_is_the_newest_closed_bars_oldest_first(make_feed):
    assert make_feed(BARS, 30).history(10) == BARS[20:30]


def test_history_is_shorter_when_the_feed_has_fewer_bars(make_feed):
    assert make_feed(BARS, 5).history(10) == BARS[:5]


def test_closed_bars_follow_the_history_without_gaps_or_overlaps(make_feed):
    feed    = make_feed(BARS, 30)
    history = feed.history(30)

    assert history + list(islice(feed.closed_bars(), 30)) == BARS


def test_stretches_without_bars_are_kept_and_not_filled(make_feed):
    feed = make_feed(GAPPED, 10)

    assert list(islice(feed.closed_bars(), len(GAPPED) - 10)) == GAPPED[10:]


def test_an_interrupted_feed_neither_loses_nor_repeats_bars(make_feed):
    feed = make_feed(BARS, 30, interrupted=True)

    assert list(islice(feed.closed_bars(), 30)) == BARS[30:]
