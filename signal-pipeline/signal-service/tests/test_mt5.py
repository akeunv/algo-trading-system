import threading
import time
from datetime import timedelta
from itertools import islice

import pytest

from fake_mt5 import FakeClock, FakeTerminal
from signal_service.core.bars import Interval
from signal_service.feeds.mt5 import Mt5Connection, Mt5Feed
from synthetic import sine_bars

BARS    = sine_bars(40)
WARMUP  = 10
START   = BARS[WARMUP - 1].open_time + timedelta(minutes=1, seconds=1)


def feed_of(lookback=None, offset=None, pc_clock_error=0, **terminal_options):
    """A feed on a fake terminal. The PC clock that the feed reads is off by `pc_clock_error` seconds."""
    lookback    = lookback or len(BARS) + 1
    clock       = FakeClock(START, until=BARS[-1].open_time + timedelta(hours=1))
    pc_clock    = lambda: clock.now + timedelta(seconds=pc_clock_error)  # noqa: E731
    terminal    = FakeTerminal(BARS, clock, **terminal_options)
    connection  = Mt5Connection(terminal, server_utc_offset=offset, clock=pc_clock, sleep=clock.sleep)
    feed        = Mt5Feed(connection, "GOLD#", Interval.M1, lookback=lookback, clock=pc_clock, sleep=clock.sleep)

    return feed, clock, terminal


def times_of_arrival(feed, clock, count):
    """The time on the clock when each of the next `count` bars came out."""
    return [clock.now for _ in islice(feed.closed_bars(), count)]


def test_bars_come_out_two_seconds_after_they_close():
    feed, clock, _ = feed_of()

    arrivals = times_of_arrival(feed, clock, 3)

    assert arrivals == [bar.open_time + timedelta(minutes=1, seconds=2) for bar in BARS[WARMUP : WARMUP + 3]]


def test_a_close_does_not_wait_for_the_first_tick_of_the_next_bar():
    feed, clock, _ = feed_of(first_tick_delay=10)

    arrivals = times_of_arrival(feed, clock, 3)

    assert arrivals == [bar.open_time + timedelta(minutes=1, seconds=2) for bar in BARS[WARMUP : WARMUP + 3]]


def test_after_a_long_break_the_newest_bars_come_and_the_gap_is_logged(caplog):
    feed, _, _ = feed_of(lookback=4, failures=range(2, 11))

    bars = list(islice(feed.closed_bars(), 3))

    assert bars == BARS[WARMUP + 2 : WARMUP + 5]
    assert "Some GOLD# 1m bars before 00:12 UTC were missed" in caplog.text
    assert "Could not read GOLD# bars" in caplog.text


def test_the_server_time_waits_for_a_fresh_tick(caplog):
    feed, clock, _ = feed_of(quiet_until=START + timedelta(minutes=3))

    feed.history(5)

    assert clock.now >= START + timedelta(minutes=3)
    assert "Waiting for GOLD# ticks to learn the server time" in caplog.text


def test_a_server_offset_from_the_settings_needs_no_ticks():
    feed, clock, _ = feed_of(offset=2, quiet_until=START + timedelta(days=1))

    assert feed.history(5) == BARS[WARMUP - 5 : WARMUP]
    assert clock.now == START


def test_the_server_time_is_learnt_from_a_tick_seen_to_arrive():
    feed, clock, _ = feed_of()

    assert feed.history(5) == BARS[WARMUP - 5 : WARMUP]
    assert clock.now == START + timedelta(seconds=1)


def test_a_symbol_outside_market_watch_is_reported():
    feed, _, _ = feed_of(visible=False)

    with pytest.raises(ValueError, match="GOLD# is not shown in Market Watch"):
        feed.history(5)


def test_a_symbol_unknown_to_the_terminal_stops_the_start_without_retries(caplog):
    feed, _, terminal = feed_of(known=False)

    with pytest.raises(ValueError, match="GOLD# is not known to the terminal"):
        feed.history(5)

    assert terminal.connects == 1
    assert "connecting again" not in caplog.text


def test_the_terminal_is_tried_again_until_it_answers(caplog):
    feed, _, terminal = feed_of(refusals=2)

    assert feed.history(5) == BARS[WARMUP - 5 : WARMUP]
    assert terminal.connects == 3
    assert caplog.text.count("Could not reach the terminal") == 2


def test_feeds_take_turns_on_the_shared_connection():
    """Two threads ask at once, and the terminal never sees two requests at the same time."""

    class SlowTerminal(FakeTerminal):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            self.inside, self.most_inside = 0, 0

        def copy_rates_from_pos(self, *args):
            self.inside += 1
            self.most_inside = max(self.most_inside, self.inside)
            time.sleep(0.05)
            self.inside -= 1
            return []

    clock       = FakeClock(START, until=START)
    terminal    = SlowTerminal(BARS, clock)
    connection  = Mt5Connection(terminal, clock=clock, sleep=clock.sleep)
    threads     = [threading.Thread(target=connection.rates, args=("GOLD#", Interval.M1, 5)) for _ in range(4)]

    for thread in threads:
        thread.start()

    for thread in threads:
        thread.join()

    assert terminal.most_inside == 1


def test_a_newer_bar_confirms_a_close_that_a_slow_pc_clock_has_not_reached():
    """The PC clock says the newest closed bar is still open, but the terminal already shows the next one."""
    feed, _, _ = feed_of(offset=2, pc_clock_error=-30)

    assert feed.history(5) == BARS[WARMUP - 5 : WARMUP]


@pytest.mark.parametrize(
    ("error", "message"),
    [(-30, "The PC clock is 30.0 s behind the server"), (30, "The PC clock is 30.0 s ahead of the server")],
    ids=["behind", "ahead"],
)
def test_a_drifting_pc_clock_is_reported_once(caplog, error, message):
    feed, _, _ = feed_of(pc_clock_error=error)

    list(islice(feed.closed_bars(), 8))

    assert caplog.text.count(message) == 1


def test_a_pc_clock_within_two_seconds_is_left_alone(caplog):
    feed, _, _ = feed_of(pc_clock_error=1.5)

    list(islice(feed.closed_bars(), 8))

    assert "PC clock" not in caplog.text
