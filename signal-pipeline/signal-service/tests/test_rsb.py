import pytest

from signal_service.core.signals import Direction
from signal_service.strategies.rsb import RsiBuy, _rsi
from synthetic import bars_from_closes, sample_bars

RSB     = RsiBuy(name="RSB", length=14, oversold=30.0, overbought=70.0, warmup=100)
SHORT   = RsiBuy(name="RSB", length=2,  oversold=30.0, overbought=80.0, warmup=1)


def test_needs_the_length_the_warmup_and_one_bar_for_the_first_change():
    assert RSB.bars_needed == 115


@pytest.mark.parametrize(
    ("closes", "direction"),
    [
        ([10.0, 9.0,  8.0,  11.0],  Direction.BUY),
        ([10.0, 11.0, 10.0, 7.0],   Direction.CLOSE_BUY),
        ([10.0, 11.0, 10.0, 13.0],  Direction.CLOSE_BUY),
        ([10.0, 11.0, 10.0, 11.0],  None),
        ([10.0, 10.0, 10.0, 10.0],  None),
    ],
    ids=[
        "rises from 0 above oversold to 75",
        "falls from 50 below oversold to 12.5",
        "rises from 50 above overbought to 87.5",
        "rises from 50 to 75 between the levels",
        "stays at 100 with no change",
    ],
)
def test_a_level_crossed_on_the_newest_bar_gives_a_direction(closes, direction):
    assert SHORT.decide(bars_from_closes(closes)) is direction


def test_signals_follow_the_sine_sample_every_40_bars():
    """The RSI rises above 30 and then above 70 eight bars later, and falls below 30 twenty bars
    after that. The sample's close repeats every 40 bars, and so do the signals."""
    bars    = sample_bars()
    n       = RSB.bars_needed
    signals = [(end, RSB.decide(bars[end - n + 1 : end + 1])) for end in range(n - 1, len(bars))]
    signals = [(end, direction) for end, direction in signals if direction]

    assert signals == [
        (114,   Direction.BUY),
        (122,   Direction.CLOSE_BUY),
        (142,   Direction.CLOSE_BUY),
        (154,   Direction.BUY),
        (162,   Direction.CLOSE_BUY),
        (182,   Direction.CLOSE_BUY),
        (194,   Direction.BUY),
    ]


def test_the_warmup_brings_the_rsi_close_to_that_of_the_whole_history():
    """With a warmup of 100 candles, the RSI stays within 0.05 of the one worked out over every
    candle of the sample, which is small next to the distance between the levels."""
    bars    = sample_bars()
    n       = RSB.bars_needed

    for end in range(n - 1, len(bars)):
        window  = _rsi(bars[end - n + 1 : end + 1], RSB.length)
        history = _rsi(bars[: end + 1],             RSB.length)

        assert window == pytest.approx(history, abs=0.05)


@pytest.mark.parametrize(
    ("inputs", "message"),
    [
        ({"length": 0},                         "length and warmup"),
        ({"warmup": 0},                         "length and warmup"),
        ({"oversold": 70.0},                    "oversold must be below"),
        ({"oversold": 0.0},                     "oversold must be below"),
        ({"overbought": 100.0},                 "oversold must be below"),
    ],
)
def test_inputs_must_make_sense(inputs, message):
    values = {"length": 14, "oversold": 30.0, "overbought": 70.0, "warmup": 100} | inputs

    with pytest.raises(ValueError, match=f"RSB: {message}"):
        RsiBuy(name="RSB", **values)
