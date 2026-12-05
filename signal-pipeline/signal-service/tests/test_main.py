import time

import pytest

import signal_service.__main__ as main
from signal_service.__main__ import build
from signal_service.core.bars import Interval
from signal_service.feeds.bybit import BybitFeed
from signal_service.feeds.mt5 import Mt5Connection
from signal_service.heartbeat import Heartbeat
from signal_service.settings import BybitSettings, FeedSettings, Mt5Settings, ReplaySettings, Settings
from signal_service.strategies.malc import MovingAverageLineCross
from signal_service.strategy_table import StrategySetting
from synthetic import SAMPLE

SETTINGS = Settings(FeedSettings("replay"), ReplaySettings(SAMPLE, speed=0))


def strategy(name, interval):
    return StrategySetting(MovingAverageLineCross(name=name, fast=9, slow=21), interval)


def test_one_runner_for_the_interval_of_the_strategies(caplog):
    runners = build(SETTINGS, {"MALC": strategy("MALC", Interval.M1)})

    assert len(runners) == 1
    assert "Running MALC on 1m replay bars, sending to 127.0.0.1:5000" in caplog.text


def test_a_replay_cannot_serve_two_intervals():
    strategies = {"MALC": strategy("MALC", Interval.M1), "MALC_SLOW": strategy("MALC_SLOW", Interval.H1)}

    with pytest.raises(ValueError, match="one interval"):
        build(SETTINGS, strategies)


def test_mt5_feeds_of_every_interval_share_one_connection(monkeypatch, caplog):
    made = []
    monkeypatch.setattr(main, "Mt5Connection", lambda *args: made.append(args) or Mt5Connection(*args))
    strategies = {"MALC": strategy("MALC", Interval.M1), "MALC_SLOW": strategy("MALC_SLOW", Interval.H1)}

    runners = build(Settings(FeedSettings("mt5"), mt5=Mt5Settings("GOLD#")), strategies, api=object())

    assert (len(runners), len(made)) == (2, 1)
    assert "Running MALC on 1m GOLD# MT5 bars, sending to 127.0.0.1:5000" in caplog.text


def test_a_bybit_feed_judges_freshness_by_bybit_time(caplog):
    settings = Settings(FeedSettings("bybit"), bybit=BybitSettings("BTCUSDT"))

    feed, clock = main.open_feed(settings, Interval.M5, warmup=21)

    assert isinstance(feed, BybitFeed)
    assert (feed.interval, feed._lookback, clock) == (Interval.M5, 22, feed.clock)

    build(settings, {"MALC": strategy("MALC", Interval.M1)})

    assert "Running MALC on 1m BTCUSDT Bybit bars, sending to 127.0.0.1:5000" in caplog.text


def test_with_a_heartbeat_each_runner_beats_under_its_interval(tmp_path):
    now         = [0.0]
    heartbeat   = Heartbeat(
        tmp_path / "service.heartbeat", clock=lambda: now[0], monotonic=lambda: now[0],
        sleep=lambda seconds: now.__setitem__(0, now[0] + seconds),
    )
    strategies  = {"MALC": strategy("MALC", Interval.M1), "MALC_SLOW": strategy("MALC_SLOW", Interval.H1)}
    settings    = Settings(FeedSettings("mt5"), mt5=Mt5Settings("GOLD#"))

    feed        = build(settings, strategies, api=object(), heartbeat=heartbeat)[0]._feed
    registered  = dict(heartbeat._beats)
    now[0]      = 7.0
    feed._sleep(0.5)
    one         = dict(heartbeat._beats)
    now[0]      = 9.0
    feed._connection._sleep(0.5)

    assert registered == {"1m": 0.0, "1h": 0.0}
    assert one == {"1m": 7.0, "1h": 0.0}
    assert heartbeat._beats == {"1m": 9.0, "1h": 9.0}


def test_a_bybit_feed_beats_for_its_own_runner(tmp_path):
    heartbeat   = Heartbeat(tmp_path / "service.heartbeat", clock=lambda: 5.0)
    heartbeat.register("5m")
    heartbeat.register("1h")
    settings    = Settings(FeedSettings("bybit"), bybit=BybitSettings("BTCUSDT"))

    feed, _ = main.open_feed(settings, Interval.M5, warmup=21, heartbeat=heartbeat)
    heartbeat._clock = lambda: 9.0
    feed._beat()

    assert heartbeat._beats == {"5m": 9.0, "1h": 5.0}


def test_a_replay_feed_beats_for_its_runner_while_it_waits(tmp_path):
    now         = [0.0]
    heartbeat   = Heartbeat(
        tmp_path / "service.heartbeat", clock=lambda: now[0], monotonic=lambda: now[0],
        sleep=lambda seconds: now.__setitem__(0, now[0] + seconds),
    )
    heartbeat.register("1m")

    feed, _ = main.open_feed(SETTINGS, Interval.M1, warmup=21, heartbeat=heartbeat)
    now[0]  = 4.0
    feed._sleep(0.5)

    assert heartbeat._beats == {"1m": 4.0}


def test_without_a_heartbeat_the_feeds_sleep_as_before():
    feed, _ = main.open_feed(Settings(FeedSettings("bybit"), bybit=BybitSettings("BTCUSDT")), Interval.M5, warmup=21)

    assert feed._sleep is time.sleep


def test_paths_default_to_the_files_next_to_the_code():
    arguments = main.parse_arguments([], environ={})

    assert (arguments.config, arguments.strategies) == (main.CONFIG_PATH, main.STRATEGIES_PATH)


def test_an_option_wins_over_the_environment(tmp_path):
    option, variable = tmp_path / "option.toml", tmp_path / "variable.toml"
    option.write_text("")
    variable.write_text("")

    arguments = main.parse_arguments(["--strategies", str(option)], environ={"SIGNAL_STRATEGIES": str(variable)})
    from_environment = main.parse_arguments([], environ={"SIGNAL_STRATEGIES": str(variable)})

    assert (arguments.strategies, from_environment.strategies) == (option, variable)


def test_a_file_named_on_purpose_must_exist(tmp_path, capsys):
    with pytest.raises(SystemExit):
        main.parse_arguments(["--config", str(tmp_path / "missing.toml")], environ={})

    assert "missing.toml does not exist" in capsys.readouterr().err
