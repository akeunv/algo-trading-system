import pytest

from trading_desk.broker import Side
from trading_desk.strategies import load_strategies


def test_strategy_table_loads():
    strategies = load_strategies()

    assert strategies["BOH"].take_profits == (0.5, 1.0, 0.0)
    assert strategies["BOH"].sides == {Side.BUY}
    assert not strategies["BOH"].reverses
    assert strategies["MALC"].reverses


@pytest.mark.parametrize(
    "row",
    [
        'volume = 0\nsides = ["BUY"]',
        "volume = 1.0\nsides = []",
        'volume = 1.0\nsides = ["HOLD"]',
        'volume = 1.0\nsides = ["BUY"]\ncloses = ["CLOSE_ALL"]',
    ],
)
def test_invalid_strategy_is_rejected(tmp_path, row):
    path = tmp_path / "strategies.toml"
    path.write_text(f"[BAD]\n{row}\n")

    with pytest.raises(ValueError):
        load_strategies(path)


def test_misspelt_key_is_named_instead_of_falling_back_to_its_default(tmp_path):
    path = tmp_path / "strategies.toml"
    path.write_text('[MALC]\nvolume = 2.0\nsides = ["BUY", "SELL"]\nstoploss = 2.0\n')

    with pytest.raises(ValueError, match="Strategy MALC has unknown keys: stoploss"):
        load_strategies(path)
