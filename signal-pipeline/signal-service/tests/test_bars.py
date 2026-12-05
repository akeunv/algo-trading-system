from datetime import UTC, datetime, timedelta, timezone

import pytest

from signal_service.core.bars import Bar, Interval

START = datetime(2026, 1, 5, tzinfo=UTC)


@pytest.mark.parametrize(
    ("text", "duration"),
    [
        ("1m",  timedelta(minutes=1)),
        ("5m",  timedelta(minutes=5)),
        ("15m", timedelta(minutes=15)),
        ("30m", timedelta(minutes=30)),
        ("1h",  timedelta(hours=1)),
        ("4h",  timedelta(hours=4)),
        ("1d",  timedelta(days=1)),
    ],
)
def test_interval_is_read_from_its_setting_name(text, duration):
    assert Interval(text).duration == duration


def test_unknown_interval_is_rejected():
    with pytest.raises(ValueError):
        Interval("2m")


@pytest.mark.parametrize(
    "prices",
    [
        (2000.0, 2001.0, 1999.0, 2000.5),
        (2000.0, 2000.0, 2000.0, 2000.0),
    ],
    ids=["usual", "flat"],
)
def test_bar_accepts_prices_in_order(prices):
    open_, high, low, close = prices

    assert Bar(START, open=open_, high=high, low=low, close=close).close == close


@pytest.mark.parametrize(
    "open_time",
    [
        datetime(2026, 1, 5),
        datetime(2026, 1, 5, tzinfo=timezone(timedelta(hours=2))),
    ],
    ids=["naive", "server time"],
)
def test_bar_time_must_be_utc(open_time):
    with pytest.raises(ValueError, match="UTC"):
        Bar(open_time, open=1.0, high=1.0, low=1.0, close=1.0)


@pytest.mark.parametrize(
    ("high", "low"),
    [
        (2000.4, 1999.0),
        (2001.0, 2000.2),
    ],
    ids=["high below close", "low above open"],
)
def test_bar_prices_must_be_in_order(high, low):
    with pytest.raises(ValueError, match="out of order"):
        Bar(START, open=2000.0, high=high, low=low, close=2000.5)
