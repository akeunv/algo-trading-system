import os
import tomllib
from collections.abc import Callable, Mapping
from dataclasses import dataclass
from pathlib import Path
from typing import Any

DEFAULT_PATH = Path(__file__).resolve().parents[1] / "config.toml"

FILLING_MODES = ("FOK", "IOC", "RETURN")

SecretReader = Callable[[str], str | None]


@dataclass(frozen=True)
class Settings:
    account: int
    server: str
    symbol: str
    filling_mode: str = "IOC"
    host: str = "127.0.0.1"
    port: int = 5000
    max_price_deviation: float = 0.01
    path: str | None = None


@dataclass(frozen=True)
class _Field:
    section: str
    key: str
    env: str
    secret: bool = False


_FIELDS = {
    "account": _Field("mt5", "account", "MT5_ACCOUNT", secret=True),
    "server": _Field("mt5", "server", "MT5_SERVER", secret=True),
    "symbol": _Field("mt5", "symbol", "MT5_SYMBOL"),
    "filling_mode": _Field("mt5", "filling_mode", "MT5_FILLING_MODE"),
    "path": _Field("mt5", "path", "MT5_PATH"),
    "host": _Field("server", "host", "TRADING_DESK_HOST"),
    "port": _Field("server", "port", "TRADING_DESK_PORT"),
    "max_price_deviation": _Field("trading", "max_price_deviation", "TRADING_DESK_MAX_PRICE_DEVIATION"),
}


def load_settings(
    path: Path = DEFAULT_PATH,
    environ: Mapping[str, str] | None = None,
    secrets: SecretReader | None = None,
) -> Settings:
    environ = os.environ if environ is None else environ
    secrets = secrets or environ.get
    file = _read_toml(path)

    values: dict[str, Any] = {}

    for name, field in _FIELDS.items():
        read = secrets if field.secret else environ.get
        value = read(field.env) or file.get(field.section, {}).get(field.key)

        if value is not None:
            values[name] = value

    missing = [_FIELDS[name].env for name in ("account", "server", "symbol") if name not in values]

    if missing:
        raise KeyError(f"Missing settings: {', '.join(missing)} (set them in the environment or {path.name})")

    values["account"] = int(values["account"])
    values["filling_mode"] = str(values.get("filling_mode", Settings.filling_mode)).upper()

    if values["filling_mode"] not in FILLING_MODES:
        raise ValueError(f"MT5_FILLING_MODE must be one of {', '.join(FILLING_MODES)}")

    # An empty path names no terminal, the same as no path.
    values["path"] = values.get("path") or None
    values["port"] = int(values.get("port", Settings.port))
    values["max_price_deviation"] = float(values.get("max_price_deviation", Settings.max_price_deviation))

    if values["max_price_deviation"] <= 0:
        raise ValueError("TRADING_DESK_MAX_PRICE_DEVIATION must be a positive percentage")

    return Settings(**values)


def _read_toml(path: Path) -> dict[str, Any]:
    if not path.exists():
        return {}

    with path.open("rb") as file:
        return tomllib.load(file)
