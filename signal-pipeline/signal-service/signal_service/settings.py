"""Reads the settings that differ from machine to machine: where the candles come from and where
the signals go.

They come from config.toml (git-ignored) and the environment. Each table of the file is one class
below, and each key one field. A key [section] name can also be set as SIGNAL_SECTION_NAME, which
wins over the file, and the file wins over the defaults. Unknown tables and keys are reported, so a
typing mistake does not pass as a default.
"""

import os
import tomllib
from collections.abc import Mapping
from dataclasses import dataclass, field, fields, replace
from pathlib import Path
from typing import Any

CONFIG_PATH = Path(__file__).resolve().parents[1] / "config.toml"

FEEDS = ("replay", "mt5", "bybit")


def env_name(section: str, key: str) -> str:
    return f"SIGNAL_{section}_{key}".upper()


def named(section: str, key: str) -> str:
    """A setting as the file and the environment name it, for messages."""
    return f"{section}.{key} ({env_name(section, key)})"


@dataclass(frozen=True)
class FeedSettings:
    kind: str | None = None

    def __post_init__(self) -> None:
        if self.kind not in FEEDS:
            raise ValueError(f"{named('feed', 'kind')} must be one of {', '.join(FEEDS)}")


@dataclass(frozen=True)
class ReplaySettings:
    path: Path | None = field(default=None, metadata={"read": Path})
    speed: float = field(default=1.0, metadata={"read": float})

    def __post_init__(self) -> None:
        if self.speed < 0:
            raise ValueError(f"{named('replay', 'speed')} must be zero or positive")


@dataclass(frozen=True)
class Mt5Settings:
    symbol: str | None = None
    path: str | None = None
    server_utc_offset: float | None = field(default=None, metadata={"read": float})
    grace: float = field(default=2.0, metadata={"read": float})

    def __post_init__(self) -> None:
        if self.grace < 0:
            raise ValueError(f"{named('mt5', 'grace')} must be zero or positive")


@dataclass(frozen=True)
class BybitSettings:
    symbol: str | None = None


@dataclass(frozen=True)
class DeskSettings:
    url: str = "http://127.0.0.1:5000/order"
    timeout: float = field(default=5.0, metadata={"read": float})

    def __post_init__(self) -> None:
        if self.timeout <= 0:
            raise ValueError(f"{named('desk', 'timeout')} must be a positive number of seconds")


@dataclass(frozen=True)
class Settings:
    feed: FeedSettings
    replay: ReplaySettings = ReplaySettings()
    mt5: Mt5Settings = Mt5Settings()
    bybit: BybitSettings = BybitSettings()
    desk: DeskSettings = DeskSettings()

    def __post_init__(self) -> None:
        if self.feed.kind == "replay" and self.replay.path is None:
            raise ValueError(f"The replay feed needs {named('replay', 'path')}")

        if self.feed.kind == "mt5" and not self.mt5.symbol:
            raise ValueError(f"The mt5 feed needs {named('mt5', 'symbol')}")

        if self.feed.kind == "bybit" and not self.bybit.symbol:
            raise ValueError(f"The bybit feed needs {named('bybit', 'symbol')}")


SECTIONS: dict[str, Any] = {item.name: item.type for item in fields(Settings)}


def load_settings(path: Path = CONFIG_PATH, environ: Mapping[str, str] | None = None) -> Settings:
    environ = os.environ if environ is None else environ
    file = _read_toml(path) if path.exists() else {}

    try:
        _check_names(file)
        sections = {name: _section(name, kind, file.get(name, {}), environ) for name, kind in SECTIONS.items()}
        settings = Settings(**sections)
    except ValueError as error:
        raise ValueError(f"{path.name}: {error}") from None

    if settings.replay.path and not settings.replay.path.is_absolute():
        replay = replace(settings.replay, path=path.parent / settings.replay.path)
        settings = replace(settings, replay=replay)

    return settings


def _section(name: str, kind: Any, table: Mapping[str, Any], environ: Mapping[str, str]) -> Any:
    values = {}

    for item in fields(kind):
        value = environ.get(env_name(name, item.name), table.get(item.name))

        if value is None:
            continue

        try:
            values[item.name] = item.metadata.get("read", str)(value)
        except ValueError:
            raise ValueError(f"{named(name, item.name)} must be a number") from None

    return kind(**values)


def _check_names(file: Mapping[str, Any]) -> None:
    for name, table in file.items():
        if name not in SECTIONS or not isinstance(table, dict):
            raise ValueError(f"unknown table {name}")

        known = {item.name for item in fields(SECTIONS[name])}

        if unknown := sorted(set(table) - known):
            raise ValueError(f"unknown keys {', '.join(f'{name}.{key}' for key in unknown)}")


def _read_toml(path: Path) -> dict[str, Any]:
    with path.open("rb") as file:
        return tomllib.load(file)
