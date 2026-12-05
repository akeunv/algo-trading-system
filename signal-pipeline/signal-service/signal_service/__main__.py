"""Puts the layers together and runs them: python -m signal_service

The strategies are grouped by interval. Each group gets its own feed and runner, and every runner
sends through a freshness check to the trading desk. With a heartbeat file, the waits of the feeds
beat for their runners, and the main thread writes the file while the runners go.
"""

import importlib
import logging
import os
import sys
import threading
import time
from argparse import ArgumentParser, Namespace
from collections import defaultdict
from collections.abc import Callable, Mapping
from datetime import datetime
from pathlib import Path
from typing import Any
from urllib.parse import urlsplit

from signal_service.core.bars import Interval
from signal_service.core.freshness import FreshSignals
from signal_service.core.ports import CandleFeed, Strategy
from signal_service.core.runner import Runner
from signal_service.feeds.bybit import BybitFeed
from signal_service.feeds.mt5 import Mt5Connection, Mt5Feed, utc_now
from signal_service.feeds.replay import ReplayFeed
from signal_service.heartbeat import Heartbeat
from signal_service.senders.desk import DeskSender
from signal_service.settings import CONFIG_PATH, Settings, load_settings
from signal_service.strategy_table import STRATEGIES_PATH, StrategySetting, load_strategies

LOG_FORMAT = "%(asctime)s.%(msecs)03d %(levelname)s  %(message)s"

LEVEL_NAMES = {
    logging.DEBUG: "dbug",
    logging.INFO: "info",
    logging.WARNING: "warn",
    logging.ERROR: "fail",
    logging.CRITICAL: "crit",
}

log = logging.getLogger("signal_service")

Clock = Callable[[], datetime]

HEARTBEAT_SECONDS = 10.0


def build(
    settings: Settings,
    strategies: dict[str, StrategySetting],
    api: Any = None,
    heartbeat: Heartbeat | None = None,
) -> list[Runner]:
    """One runner for each interval that the strategies use.

    The MT5 feeds share one connection to the terminal. `api` is the MetaTrader5 package, which is
    imported here when it is not given. Each runner beats under the name of its interval, and a wait
    of the shared connection beats for all of them, since they all wait for it.
    """
    groups: dict[Interval, list[Strategy]] = defaultdict(list)

    for setting in strategies.values():
        groups[setting.interval].append(setting.strategy)

    if settings.feed.kind == "replay" and len(groups) > 1:
        raise ValueError("A replay file holds one interval, but the strategies use several")

    connection = None

    if settings.feed.kind == "mt5":
        api = api or importlib.import_module("MetaTrader5")
        sleep = heartbeat.sleeper_all() if heartbeat else time.sleep
        connection = Mt5Connection(api, settings.mt5.path, settings.mt5.server_utc_offset, utc_now, sleep)

    runners = []

    for interval, group in groups.items():
        if heartbeat:
            heartbeat.register(interval.value)

        warmup = max(strategy.bars_needed for strategy in group)
        feed, clock = open_feed(settings, interval, warmup, connection, heartbeat)
        sender = FreshSignals(DeskSender(settings.desk.url, settings.desk.timeout), interval, clock)
        runners.append(Runner(feed, group, sender))

        names = ", ".join(strategy.name for strategy in group)
        log.info("Running %s on %s %s bars, sending to %s", names, interval.value, _source(settings), _host(settings))

    return runners


def open_feed(
    settings: Settings,
    interval: Interval,
    warmup: int,
    connection: Mt5Connection | None = None,
    heartbeat: Heartbeat | None = None,
) -> tuple[CandleFeed, Clock]:
    """The feed for one interval, and the clock that tells how old its bars are."""
    key = interval.value
    sleep = heartbeat.sleeper(key) if heartbeat else time.sleep

    if settings.feed.kind == "replay":
        assert settings.replay.path is not None
        replay = ReplayFeed.from_csv(settings.replay.path, interval, warmup, settings.replay.speed, sleep)
        return replay, replay.clock

    if settings.feed.kind == "mt5" and connection:
        assert settings.mt5.symbol is not None
        mt5 = Mt5Feed(
            connection, settings.mt5.symbol, interval, lookback=warmup + 1, grace=settings.mt5.grace, sleep=sleep
        )
        return mt5, utc_now

    if settings.feed.kind == "bybit":
        assert settings.bybit.symbol is not None
        beat = (lambda: heartbeat.beat(key)) if heartbeat else (lambda: None)
        bybit = BybitFeed(settings.bybit.symbol, interval, lookback=warmup + 1, sleep=sleep, beat=beat)
        return bybit, bybit.clock

    raise ValueError(f"Unknown feed {settings.feed.kind}")


def run_all(runners: list[Runner], heartbeat: Heartbeat | None = None) -> None:
    """Runs every runner in its own thread, and stops when the first one ends.

    With a heartbeat, the main thread writes its file every ten seconds until then.
    """
    ended = threading.Event()
    failed = []

    def run(runner: Runner) -> None:
        try:
            runner.run()
        except Exception:
            log.exception("A runner stopped")
            failed.append(runner)
        finally:
            ended.set()

    for runner in runners:
        threading.Thread(target=run, args=(runner,), daemon=True).start()

    while not ended.wait(HEARTBEAT_SECONDS):
        if heartbeat:
            heartbeat.write()

    if failed:
        sys.exit(1)


def parse_arguments(argv: list[str] | None = None, environ: Mapping[str, str] | None = None) -> Namespace:
    """Where the settings, the strategy table and the heartbeat file are. An option wins over the
    environment, and the environment over the files next to the code. A settings file or strategy
    table named on purpose must exist. The heartbeat file is made when it is missing, and there is
    none by default.
    """
    environ = os.environ if environ is None else environ
    parser = ArgumentParser(prog="python -m signal_service", description="Send strategy signals to the trading desk.")
    parser.add_argument("--config", type=Path, help="the settings file (SIGNAL_CONFIG); default config.toml")
    parser.add_argument(
        "--strategies", type=Path, help="the strategy table (SIGNAL_STRATEGIES); default strategies.toml"
    )
    parser.add_argument(
        "--heartbeat", help="the file to keep touching while the runners go (SIGNAL_HEARTBEAT); default none"
    )
    arguments = parser.parse_args(argv)
    heartbeat = environ.get("SIGNAL_HEARTBEAT") if arguments.heartbeat is None else arguments.heartbeat
    arguments.heartbeat = Path(heartbeat) if heartbeat else None

    for name, variable, default in (
        ("config", "SIGNAL_CONFIG", CONFIG_PATH),
        ("strategies", "SIGNAL_STRATEGIES", STRATEGIES_PATH),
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

    heartbeat = Heartbeat(arguments.heartbeat) if arguments.heartbeat else None
    runners = build(load_settings(arguments.config), load_strategies(arguments.strategies), heartbeat=heartbeat)
    run_all(runners, heartbeat)
    log.info("The feed has no more bars")


def _source(settings: Settings) -> str:
    if settings.feed.kind == "mt5":
        return f"{settings.mt5.symbol} MT5"

    if settings.feed.kind == "bybit":
        return f"{settings.bybit.symbol} Bybit"

    return "replay"


def _host(settings: Settings) -> str:
    return urlsplit(settings.desk.url).netloc or settings.desk.url


if __name__ == "__main__":
    main()
