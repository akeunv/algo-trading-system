from dataclasses import replace
from datetime import timedelta

import pytest

from signal_service.core.bars import Interval
from signal_service.feeds.replay import ReplayFeed, read_bars, write_bars
from synthetic import SAMPLE, sample_bars, sine_bars, without


def replay(bars, warmup=1, speed=0):
    waits = []
    feed = ReplayFeed(bars, Interval.M1, warmup, speed=speed, sleep=waits.append)

    return list(feed.closed_bars()), waits


def test_bars_survive_a_round_trip_through_csv(tmp_path):
    path = tmp_path / "bars.csv"
    bars = sine_bars(5)

    write_bars(path, bars)

    assert read_bars(path) == bars
    assert path.read_text(encoding="utf-8").splitlines()[1] == "2026-01-05T00:00:00Z,2000.0,2000.3,1999.7,2000.0,10.0"


def test_sample_file_is_the_synthetic_series():
    assert read_bars(SAMPLE) == sample_bars(), "Run python tests/synthetic.py to write the sample again"


def test_replay_reads_a_csv_file(tmp_path):
    path = tmp_path / "bars.csv"
    write_bars(path, sine_bars(10))

    feed = ReplayFeed.from_csv(path, Interval.M1, warmup=4)

    assert feed.history(4) == sine_bars(10)[:4]
    assert list(feed.closed_bars()) == sine_bars(10)[4:]


def test_speed_zero_does_not_wait():
    bars, waits = replay(sine_bars(5), speed=0)

    assert (len(bars), waits) == (4, [])


def test_waits_follow_the_time_between_bars_and_the_speed():
    _, waits = replay(without(sine_bars(6), [3, 4]), speed=60)

    assert waits == [1.0, 1.0, 3.0]


@pytest.mark.parametrize(
    ("text", "message"),
    [
        ("open_time,close\n",                                                       "first line"),
        ("open_time,open,high,low,close,volume\n2026-01-05T00:00:00,1,1,1,1,0\n",   "line 2"),
        ("open_time,open,high,low,close,volume\n2026-01-05T00:00:00Z,1,1,1\n",      "line 2"),
        ("open_time,open,high,low,close,volume\n2026-01-05T00:00:00Z,1,x,1,1,0\n",  "line 2"),
    ],
    ids=["header", "no time zone", "missing column", "not a number"],
)
def test_bad_csv_is_rejected_with_its_place(tmp_path, text, message):
    path = tmp_path / "bars.csv"
    path.write_text(text, encoding="utf-8")

    with pytest.raises(ValueError, match=message):
        read_bars(path)


@pytest.mark.parametrize(
    ("position", "shift"),
    [
        (1, timedelta(minutes=-2)),
        (1, timedelta(minutes=-1)),
        (2, timedelta(seconds=30)),
    ],
    ids=["out of order", "repeated", "not whole intervals"],
)
def test_bars_must_be_spaced_by_whole_intervals(position, shift):
    bars            = sine_bars(3)
    bars[position]  = replace(bars[position], open_time=bars[position].open_time + shift)

    with pytest.raises(ValueError, match="whole number"):
        ReplayFeed(bars, Interval.M1, warmup=0)


@pytest.mark.parametrize(("warmup", "speed"), [(-1, 0), (4, 0), (1, -1)])
def test_warmup_and_speed_are_checked(warmup, speed):
    with pytest.raises(ValueError, match="warmup|speed"):
        ReplayFeed(sine_bars(3), Interval.M1, warmup, speed=speed)


def test_the_clock_is_the_close_of_the_newest_bar_handed_out():
    bars    = sine_bars(4)
    minute  = timedelta(minutes=1)
    feed    = ReplayFeed(bars, Interval.M1, warmup=2)

    times = [feed.clock()] + [feed.clock() for _ in feed.closed_bars()]

    assert times == [bars[1].open_time + minute, bars[2].open_time + minute, bars[3].open_time + minute]


def test_the_clock_needs_a_bar():
    with pytest.raises(RuntimeError):
        ReplayFeed(sine_bars(2), Interval.M1, warmup=0).clock()
