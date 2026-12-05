"""The strategy plugins and the table that finds them by kind.

A plugin is added by writing a class that keeps the Strategy port, gives itself a `kind`, and is
listed in STRATEGIES. strategies.toml then names the kind for each strategy it runs.
"""

from typing import Any

from signal_service.core.ports import Strategy
from signal_service.strategies.malc import MovingAverageLineCross
from signal_service.strategies.rsb import RsiBuy

STRATEGIES: dict[str, type] = {plugin.kind: plugin for plugin in (MovingAverageLineCross, RsiBuy)}


def create(kind: str, name: str, **inputs: Any) -> Strategy:
    """A strategy called `name`, made from the plugin of the given kind with the given inputs."""
    if kind not in STRATEGIES:
        raise KeyError(f"{name}: unknown kind {kind}. Known kinds: {', '.join(sorted(STRATEGIES))}")

    try:
        strategy: Strategy = STRATEGIES[kind](name=name, **inputs)
    except TypeError as error:
        raise ValueError(f"{name}: {error}") from None

    return strategy
