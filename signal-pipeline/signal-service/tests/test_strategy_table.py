import pytest

from signal_service.core.bars import Interval
from signal_service.strategies.malc import MovingAverageLineCross
from signal_service.strategy_table import load_strategies

MALC_ROW = 'kind = "MALC"\ninterval = "1m"\ninputs = { fast = 9, slow = 21 }\n'


def write_strategies(tmp_path, text):
    path = tmp_path / "strategies.toml"
    path.write_text(text, encoding="utf-8")
    return path


def test_reads_the_committed_strategies():
    settings = load_strategies()

    assert settings["MALC"].strategy == MovingAverageLineCross(name="MALC", fast=9, slow=21)
    assert settings["MALC"].interval is Interval.M1


def test_one_kind_can_run_under_two_names(tmp_path):
    text = f"[MALC]\n{MALC_ROW}\n[MALC_SLOW]\n" + 'kind = "MALC"\ninterval = "1h"\ninputs = { fast = 20, slow = 50 }\n'

    settings = load_strategies(write_strategies(tmp_path, text))

    assert settings["MALC_SLOW"].strategy == MovingAverageLineCross(name="MALC_SLOW", fast=20, slow=50)
    assert (settings["MALC"].interval, settings["MALC_SLOW"].interval) == (Interval.M1, Interval.H1)


@pytest.mark.parametrize(
    ("text", "message"),
    [
        ("",                                                            "no strategies are listed"),
        ('MALC = "x"\n',                                                "MALC: the entry must be a table"),
        ("[MALC]\n" + MALC_ROW + "volume = 2.0\n",                      "MALC: unknown keys volume"),
        ('[MALC]\ninterval = "1m"\n',                                   "MALC: a kind is needed"),
        ('[MALC]\nkind = "MALC"\ninterval = "2m"\n',                    "MALC: an interval is needed"),
        ('[MALC]\nkind = "MALC"\ninterval = "1m"\ninputs = 9\n',        "MALC: inputs must be a table"),
        ('[MALC]\nkind = "NOPE"\ninterval = "1m"\n',                    "MALC: unknown kind NOPE. Known kinds: MALC"),
        ("[MALC]\n" + MALC_ROW.replace(", slow = 21", ""),              "MALC: .*slow"),
        ("[MALC]\n" + MALC_ROW.replace("slow", "length"),               "MALC: .*length"),
        ("[MALC]\n" + MALC_ROW.replace("fast = 9", "fast = 30"),        "MALC: fast must be"),
    ],
    ids=[
        "empty", "not a table", "unknown key", "no kind", "bad interval", "inputs not a table",
        "unknown kind", "missing input", "unknown input", "invalid input",
    ],
)
def test_mistakes_are_reported_with_the_file_and_the_strategy(tmp_path, text, message):
    with pytest.raises(ValueError, match=f"strategies.toml: {message}"):
        load_strategies(write_strategies(tmp_path, text))

