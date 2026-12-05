from datetime import UTC, datetime, timedelta, timezone

import pytest

from signal_service.core.signals import Direction, Signal

START = datetime(2026, 1, 5, tzinfo=UTC)


def test_direction_is_read_from_the_desk_value():
    assert Direction("CLOSE_BUY") is Direction.CLOSE_BUY
    assert str(Direction.BUY) == "BUY"


def test_unknown_direction_is_rejected():
    with pytest.raises(ValueError):
        Direction("HOLD")


def test_signal_keeps_the_bar_it_came_from():
    signal = Signal("MALC", Direction.BUY, 2000.5, START)

    assert (signal.strategy, signal.direction, signal.price, signal.bar_time) == ("MALC", Direction.BUY, 2000.5, START)


def test_signal_time_must_be_utc():
    with pytest.raises(ValueError, match="UTC"):
        Signal("MALC", Direction.BUY, 2000.5, datetime(2026, 1, 5, tzinfo=timezone(timedelta(hours=2))))
