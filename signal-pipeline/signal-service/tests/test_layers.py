import ast
import sys
from pathlib import Path

import pytest

PACKAGE = Path(__file__).resolve().parents[1] / "signal_service"
LAYERS  = ("core", "strategies", "feeds", "senders")


def imported_names(source):
    names = []

    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Import):
            names += [alias.name for alias in node.names]
        elif isinstance(node, ast.ImportFrom):
            names.append("." * node.level + (node.module or ""))

    return names


def within(name, package):
    return name == package or name.startswith(package + ".")


def allowed(layer, name):
    """What each layer may import. Relative imports count as internal and are never allowed."""
    standard  = name.split(".")[0] in sys.stdlib_module_names
    internal  = name.startswith(".") or within(name, "signal_service")
    core      = within(name, "signal_service.core")
    own       = within(name, f"signal_service.{layer}")

    rules = {
        "core":         standard or own,
        "strategies":   standard or core or own,
        "feeds":        core or own or not internal,
        "senders":      core or own or not internal,
    }

    return rules[layer]


def violations(layer, source):
    return [name for name in imported_names(source) if not allowed(layer, name)]


def layer_of(path):
    first = path.relative_to(PACKAGE).parts[0]

    return first if first in LAYERS else None


def test_every_module_imports_only_what_its_layer_allows():
    found = {}

    for path in sorted(PACKAGE.rglob("*.py")):
        layer = layer_of(path)

        if layer and (names := violations(layer, path.read_text(encoding="utf-8"))):
            found[str(path.relative_to(PACKAGE))] = names

    assert found == {}


@pytest.mark.parametrize(
    ("layer", "line", "allowed_here"),
    [
        ("core",        "from datetime import UTC",                         True),
        ("core",        "from signal_service.core.bars import Bar",         True),
        ("core",        "import MetaTrader5",                               False),
        ("core",        "from signal_service.strategies import malc",       False),
        ("core",        "from signal_service.feeds import mt5",             False),
        ("core",        "from signal_service.senders import desk",          False),
        ("core",        "from .bars import Bar",                            False),
        ("strategies",  "from signal_service.core.bars import Bar",         True),
        ("strategies",  "from signal_service.strategies import malc",       True),
        ("strategies",  "import MetaTrader5",                               False),
        ("strategies",  "from signal_service.feeds import mt5",             False),
        ("feeds",       "import MetaTrader5",                               True),
        ("feeds",       "from websockets.sync.client import connect",       True),
        ("feeds",       "from signal_service.core.bars import Bar",         True),
        ("feeds",       "from signal_service.feeds import replay",          True),
        ("feeds",       "from signal_service.strategies import malc",       False),
        ("feeds",       "from signal_service.senders import desk",          False),
        ("feeds",       "from signal_service.settings import Settings",     False),
        ("senders",     "from urllib.request import urlopen",               True),
        ("senders",     "from signal_service.core.signals import Signal",   True),
        ("senders",     "from signal_service.feeds import replay",          False),
        ("senders",     "from signal_service.strategies import malc",       False),
    ],
)
def test_layer_rules(layer, line, allowed_here):
    assert (violations(layer, line) == []) is allowed_here
