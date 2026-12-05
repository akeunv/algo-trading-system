import pytest

from signal_service.core.window import BarWindow
from synthetic import sine_bars

BARS = sine_bars(5)


def window_of(bars, size=3):
    window = BarWindow(size)

    for bar in bars:
        window.add(bar)

    return window


def test_keeps_the_newest_bars_up_to_its_size():
    assert window_of(BARS).latest(3) == BARS[2:5]


def test_gives_nothing_while_fewer_bars_have_arrived():
    window = window_of(BARS[:2])

    assert (window.latest(3), window.latest(2)) == (None, BARS[:2])


def test_leaves_out_a_repeated_or_older_bar():
    window = window_of(BARS[:3])

    assert (window.add(BARS[2]), window.add(BARS[1])) == (False, False)
    assert window.latest(3) == BARS[:3]


def test_needs_room_for_a_bar():
    with pytest.raises(ValueError):
        BarWindow(0)
