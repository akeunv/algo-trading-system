from datetime import UTC, datetime, timedelta

import pytest

from fakes import RecordingSender
from signal_service.core.bars import Interval
from signal_service.core.freshness import FreshSignals
from signal_service.core.signals import Direction, Signal

BAR_TIME    = datetime(2026, 1, 5, 10, 58, tzinfo=UTC)
CLOSED      = BAR_TIME + timedelta(minutes=1)
SIGNAL      = Signal("MALC", Direction.SELL, 1999.8, BAR_TIME)


def send_at(now):
    sender = RecordingSender()
    FreshSignals(sender, Interval.M1, clock=lambda: now).send(SIGNAL)
    return sender.sent


@pytest.mark.parametrize(
    "after_close",
    [timedelta(seconds=0), timedelta(seconds=2), timedelta(minutes=1)],
    ids=["at the close", "just after", "one interval later"],
)
def test_a_fresh_signal_is_passed_on(after_close):
    assert send_at(CLOSED + after_close) == [SIGNAL]


def test_a_signal_on_an_old_bar_is_held_back_and_logged(caplog):
    assert send_at(CLOSED + timedelta(minutes=3)) == []
    assert "Skipped MALC SELL at 1999.8: the 10:58 UTC bar closed 3 min ago" in caplog.text
