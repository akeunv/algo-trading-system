"""The promises that every strategy in strategies.toml keeps, and its match with the trading desk.

The strategies are made from the committed strategies.toml, so the tests check the settings that
the service runs with. A new strategy joins these tests by being listed there.
"""

import tomllib
from pathlib import Path

import pytest

from signal_service.core.signals import Direction
from signal_service.strategy_table import load_strategies
from synthetic import sample_bars

DESK_STRATEGIES = Path(__file__).resolve().parents[2] / "trading-desk" / "strategies.toml"
SETTINGS        = load_strategies()
BARS            = sample_bars()


@pytest.fixture(params=sorted(SETTINGS))
def strategy(request):
    return SETTINGS[request.param].strategy


def windows(strategy):
    """Every run of exactly `bars_needed` bars in the sample, as the runner would pass them."""
    n = strategy.bars_needed

    return [BARS[end - n + 1 : end + 1] for end in range(n - 1, len(BARS))]


def test_answers_with_a_direction_or_none(strategy):
    answers = [strategy.decide(window) for window in windows(strategy)]

    assert all(answer is None or isinstance(answer, Direction) for answer in answers)


def test_same_bars_give_the_same_answer_in_any_order(strategy):
    forward     = [strategy.decide(window) for window in windows(strategy)]
    backward    = [strategy.decide(window) for window in reversed(windows(strategy))]

    assert forward == backward[::-1]


def test_does_not_change_the_bars_it_is_given(strategy):
    window  = windows(strategy)[0]
    before  = list(window)

    strategy.decide(window)

    assert window == before


def test_is_known_to_the_desk_with_every_direction_it_gives(strategy):
    desk    = tomllib.loads(DESK_STRATEGIES.read_text(encoding="utf-8"))
    given   = {strategy.decide(window) for window in windows(strategy)} - {None}

    assert strategy.name in desk
    assert given <= set(desk[strategy.name]["sides"]) | set(desk[strategy.name].get("closes", []))
