import importlib
import logging
import os
from argparse import ArgumentParser, Namespace
from collections.abc import Mapping
from pathlib import Path
from types import ModuleType

from flask import Flask
from waitress import serve

from trading_desk.app import create_app
from trading_desk.broker import Mt5Broker
from trading_desk.desk import TradingDesk
from trading_desk.settings import DEFAULT_PATH as CONFIG_PATH
from trading_desk.settings import Settings, load_settings
from trading_desk.strategies import DEFAULT_PATH as STRATEGIES_PATH
from trading_desk.strategies import Strategy, load_strategies

LOG_FORMAT = "%(asctime)s.%(msecs)03d %(levelname)s  %(message)s"

LEVEL_NAMES = {
    logging.DEBUG: "dbug",
    logging.INFO: "info",
    logging.WARNING: "warn",
    logging.ERROR: "fail",
    logging.CRITICAL: "crit",
}


def build(settings: Settings, strategies: dict[str, Strategy], api: ModuleType) -> Flask:
    broker = Mt5Broker(api, settings.symbol, settings.filling_mode, settings.path)
    broker.connect(settings.account, settings.server)

    return create_app(TradingDesk(broker, strategies, settings.max_price_deviation))


def parse_arguments(argv: list[str] | None = None, environ: Mapping[str, str] | None = None) -> Namespace:
    """Where the settings and the strategy table are. An option wins over the environment, and the
    environment over the files next to the code. A file named on purpose must exist.
    """
    environ = os.environ if environ is None else environ
    parser = ArgumentParser(prog="python -m trading_desk", description="Turn trading signals into MetaTrader 5 orders.")
    parser.add_argument("--config", type=Path, help="the settings file (TRADING_DESK_CONFIG); default config.toml")
    parser.add_argument(
        "--strategies", type=Path, help="the strategy table (TRADING_DESK_STRATEGIES); default strategies.toml"
    )
    arguments = parser.parse_args(argv)

    for name, variable, default in (
        ("config", "TRADING_DESK_CONFIG", CONFIG_PATH),
        ("strategies", "TRADING_DESK_STRATEGIES", STRATEGIES_PATH),
    ):
        chosen = getattr(arguments, name) or (Path(environ[variable]) if environ.get(variable) else None)

        if chosen and not chosen.is_file():
            parser.error(f"{chosen} does not exist")

        setattr(arguments, name, chosen or default)

    return arguments


def main(argv: list[str] | None = None) -> None:
    arguments = parse_arguments(argv)

    for level, name in LEVEL_NAMES.items():
        logging.addLevelName(level, name)

    logging.basicConfig(level=logging.INFO, format=LOG_FORMAT, datefmt="%m-%d %H:%M:%S")

    settings = load_settings(arguments.config)
    app = build(settings, load_strategies(arguments.strategies), importlib.import_module("MetaTrader5"))

    serve(app, host=settings.host, port=settings.port)


if __name__ == "__main__":
    main()
