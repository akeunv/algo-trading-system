from pathlib import Path

import pytest

import pine_lint

CLEAN = """//@version=6
strategy(
    title       = "Alpha Beta",
    shorttitle  = "ABC"
)

in_length = input.int(
    defval  = 14,
    title   = "Length"
)

alert_text(action) =>
    price = str.tostring(close, format.mintick)
    "ABC: " + action + " at " + price

ma_fast = ta.sma(close, in_length)
is_bull = ta.crossover(close,     ma_fast)
is_bear = ta.crossunder(close,    ma_fast)

if barstate.isconfirmed and is_bull
    strategy.entry(
        id              = "L",
        direction       = strategy.long,
        alert_message   = alert_text("buy")
    )
"""


def lint(tmp_path: Path, text: str, name: str = "alpha-beta.pine") -> list[str]:
    path = tmp_path / "strategies" / name
    path.parent.mkdir(exist_ok=True)
    path.write_text(text, encoding="utf-8")
    return [issue.rule for issue in pine_lint.lint_file(path)]


def test_clean_script_has_no_issues(tmp_path):
    assert lint(tmp_path, CLEAN) == []


FAST = "ma_fast = ta.sma(close, in_length)"
BULL = "is_bull = ta.crossover(close,     ma_fast)"


@pytest.mark.parametrize(
    ("rule", "old", "new"),
    [
        ("whitespace",      FAST,                       FAST + " " * 60),
        ("comment",         FAST,                       FAST + " // fast"),
        ("alignment",       BULL,                       BULL.replace("     ", "   ")),
        ("conditional-ta",  BULL,                       "is_bull = is_bear or ta.cross(close, ma_fast)"),
        ("input-name",      "in_length = input.int(",   "length = input.int("),
        ("version",         "//@version=6",             "//@version=5"),
    ],
)
def test_rule_violations_are_reported(tmp_path, rule, old, new):
    assert rule in lint(tmp_path, CLEAN.replace(old, new, 1))


def test_long_lines_are_reported(tmp_path):
    long_line = "x = " + "1 + " * 20 + "1\n"
    assert "line-length" in lint(tmp_path, CLEAN + long_line)


def test_column_matching_the_line_above_is_aligned(tmp_path):
    text = CLEAN + "limit = close * (1 + in_profit * 0.01)\nstop  = close * (1 - in_stop   * 0.01)\n"
    assert "alignment" not in lint(tmp_path, text)


def test_file_names_are_kebab_case(tmp_path):
    assert "file-name" in lint(tmp_path, CLEAN, name="alpha_beta.pine")


def test_repository_scripts_pass():
    assert pine_lint.main([]) == 0
