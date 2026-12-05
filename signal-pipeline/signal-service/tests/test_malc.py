import pytest

from signal_service.core.signals import Direction
from signal_service.strategies.malc import MovingAverageLineCross
from synthetic import bars_from_closes, sample_bars

MALC = MovingAverageLineCross(name="MALC", fast=9, slow=21)
FLAT = [2000.0] * 21


def decide(closes):
    return MALC.decide(bars_from_closes(closes)[-MALC.bars_needed :])


def test_needs_one_bar_more_than_the_slow_average():
    assert MALC.bars_needed == 22


@pytest.mark.parametrize(
    ("closes", "direction"),
    [
        (FLAT + [2001.0],   Direction.BUY),
        (FLAT + [1999.0],   Direction.SELL),
        (FLAT + [2000.0],   None),
    ],
    ids=["fast rises above slow", "fast falls below slow", "no cross"],
)
def test_a_cross_on_the_newest_bar_gives_a_direction(closes, direction):
    assert decide(closes) is direction


def test_no_signal_while_the_fast_average_stays_above():
    rising = [2000.0 + i for i in range(30)]

    assert [decide(rising[: end + 1]) for end in range(21, 30)] == [None] * 9


def test_signals_alternate_every_half_period_of_the_sine_sample():
    """The sample's close goes up and down every 40 bars, so the averages cross every 20."""
    bars    = sample_bars()
    n       = MALC.bars_needed
    signals = [(end, MALC.decide(bars[end - n + 1 : end + 1])) for end in range(n - 1, len(bars))]
    signals = [(end, direction) for end, direction in signals if direction]

    directions  = [direction for _, direction in signals]
    gaps        = {later - earlier for (earlier, _), (later, _) in zip(signals, signals[1:], strict=False)}

    assert len(signals) == 8
    assert all(this != that for this, that in zip(directions, directions[1:], strict=False))
    assert gaps == {20}


@pytest.mark.parametrize(("fast", "slow"), [(0, 21), (21, 21), (30, 21)])
def test_fast_must_be_shorter_than_slow(fast, slow):
    with pytest.raises(ValueError, match="MALC: fast"):
        MovingAverageLineCross(name="MALC", fast=fast, slow=slow)
