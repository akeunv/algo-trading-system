import re
from pathlib import Path

import pytest

ROOT    = Path(__file__).resolve().parent.parent
FOLDERS = ["strategies", "indicators"]

INPUT   = re.compile(r"^(in_\w+)\s*=\s*input\.(\w+)\(\n(.*?)\n\)", re.MULTILINE | re.DOTALL)
FIELD   = re.compile(r"^\s+(\w+)\s*=\s*(.+?),?$", re.MULTILINE)
SCRIPT  = re.compile(r"The script is \[`([\w-]+\.pine)`\]")
NUMBER  = re.compile(r"-?\d+(\.\d+)?")


def code_inputs(path: Path) -> dict[str, tuple[str, str]]:
    """Map the title of each input to its kind and its default, as the script declares them."""
    inputs = {}

    for _name, kind, body in INPUT.findall(path.read_text(encoding="utf-8")):
        fields  = dict(FIELD.findall(body))
        title   = fields["title"].strip('"')

        if title:
            inputs[title] = (kind, fields["defval"])

    return inputs


def readme_inputs(folder: str) -> dict[str, dict[str, str]]:
    """Map each script file to the rows of the input table in its section of the README."""
    text        = (ROOT / folder / "README.md").read_text(encoding="utf-8")
    sections    = {}

    for section in re.split(r"^## ", text, flags=re.MULTILINE):
        script = SCRIPT.search(section)

        if not script:
            continue

        rows    = re.findall(r"^\| (.+?) \| (.+?) \|$", section, re.MULTILINE)
        table   = {name: value for name, value in rows if name not in ("Input", "---")}
        sections[script.group(1)] = table

    return sections


def scripts() -> list[tuple[str, str]]:
    return [(folder, path.name) for folder in FOLDERS for path in sorted((ROOT / folder).glob("*.pine"))]


def expected_cell(kind: str, default: str) -> str | None:
    """The start of the table cell that matches a default, or None when the test does not compare it."""
    if kind == "bool":
        return {"true": "on", "false": "off"}[default]

    if kind in ("int", "float") and NUMBER.fullmatch(default):
        return default

    if kind == "string" and default.startswith('"'):
        return "`" + default.strip('"') + "`"

    return None


@pytest.mark.parametrize(("folder", "name"), scripts())
def test_readme_has_a_section_for_each_script(folder, name):
    assert name in readme_inputs(folder)


@pytest.mark.parametrize(("folder", "name"), scripts())
def test_readme_lists_the_inputs_of_each_script(folder, name):
    assert set(readme_inputs(folder)[name]) == set(code_inputs(ROOT / folder / name))


@pytest.mark.parametrize(("folder", "name"), scripts())
def test_readme_gives_the_defaults_of_each_script(folder, name):
    table = readme_inputs(folder)[name]

    for title, (kind, default) in code_inputs(ROOT / folder / name).items():
        cell    = table[title]
        start   = expected_cell(kind, default)

        if start is None:
            continue

        if kind in ("int", "float"):
            first = cell.split()[0]
            assert float(first) == float(start), f"{title}: {cell} != {default}"
        else:
            assert cell.startswith(start), f"{title}: {cell} != {default}"
