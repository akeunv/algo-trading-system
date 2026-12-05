import pytest

from fakes import ListFeed, RecordingSender, ScriptedStrategy
from signal_service.core.runner import Runner
from signal_service.core.signals import Direction, Signal
from synthetic import sine_bars

BARS = sine_bars(10)


def run(history, stream, *strategies):
    sender = RecordingSender()
    Runner(ListFeed(history, stream), strategies, sender).run()
    return sender.sent


def test_a_strategy_is_not_asked_until_it_has_the_bars_it_needs(caplog):
    strategy = ScriptedStrategy("S", bars_needed=4)

    run(BARS[:2], BARS[2:], strategy)

    assert [len(bars) for bars in strategy.calls] == [4] * 7
    assert strategy.calls[0] == BARS[0:4]
    assert "S waits for 4 bars, 2 available" in caplog.text


def test_history_bars_prepare_but_do_not_ask():
    strategy = ScriptedStrategy("S", bars_needed=3)

    run(BARS[:5], BARS[5:7], strategy)

    assert strategy.calls == [BARS[3:6], BARS[4:7]]


def test_a_repeated_or_older_bar_is_handled_once():
    strategy = ScriptedStrategy("S", bars_needed=1)

    run([], [BARS[0], BARS[1], BARS[1], BARS[0], BARS[2]], strategy)

    assert strategy.calls == [[BARS[0]], [BARS[1]], [BARS[2]]]


def test_each_strategy_gets_exactly_its_own_number_of_bars():
    short, long = ScriptedStrategy("SHORT", bars_needed=2), ScriptedStrategy("LONG", bars_needed=5)

    run(BARS[:5], BARS[5:6], short, long)

    assert (short.calls, long.calls) == ([BARS[4:6]], [BARS[1:6]])


def test_a_direction_becomes_a_signal_at_the_close_of_its_bar():
    bar         = BARS[6]
    strategy    = ScriptedStrategy("MALC", bars_needed=2, answers={bar.open_time: Direction.BUY})

    assert run(BARS[:5], BARS[5:8], strategy) == [Signal("MALC", Direction.BUY, bar.close, bar.open_time)]


def test_a_failing_strategy_is_logged_and_the_others_carry_on(caplog):
    broken      = ScriptedStrategy("BROKEN", bars_needed=1, fails_at=BARS[1].open_time)
    working     = ScriptedStrategy("WORKING", bars_needed=1, answers={BARS[2].open_time: Direction.SELL})

    sent = run([], BARS[:3], broken, working)

    assert [signal.strategy for signal in sent] == ["WORKING"]
    assert len(broken.calls) == 3
    assert "BROKEN failed on the 00:01 UTC bar" in caplog.text


def test_needs_a_strategy():
    with pytest.raises(ValueError):
        Runner(ListFeed([], []), [], RecordingSender())


def readings(*values):
    """A timer that gives these readings in turn: a start and an end for each strategy."""
    return iter(values).__next__


def test_a_slow_bar_is_reported_with_the_slowest_strategy(caplog):
    quick, slow = ScriptedStrategy("QUICK", bars_needed=1), ScriptedStrategy("SLOW", bars_needed=1)
    timer       = readings(0.0, 0.5, 0.5, 6.5)

    Runner(ListFeed([], BARS[:1]), [quick, slow], RecordingSender(), timer=timer).run()

    assert "Took 6.5 s on the 00:00 UTC bar, over a tenth of the 1m interval; slowest SLOW 6.0 s" in caplog.text


def test_a_quick_bar_is_not_reported(caplog):
    strategy = ScriptedStrategy("QUICK", bars_needed=1)

    Runner(ListFeed([], BARS[:1]), [strategy], RecordingSender(), timer=readings(0.0, 5.9)).run()

    assert "Took" not in caplog.text
