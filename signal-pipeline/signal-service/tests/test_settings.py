import pytest

from signal_service.settings import (
    BybitSettings,
    DeskSettings,
    FeedSettings,
    Mt5Settings,
    ReplaySettings,
    Settings,
    load_settings,
)

REPLAY  = '[feed]\nkind = "replay"\n[replay]\npath = "bars.csv"\n'
MT5     = '[feed]\nkind = "mt5"\n[mt5]\nsymbol = "GOLD#"\n'


def write_config(tmp_path, text):
    path = tmp_path / "config.toml"
    path.write_text(text, encoding="utf-8")
    return path


def test_reads_the_file_with_defaults_for_the_rest(tmp_path):
    settings = load_settings(write_config(tmp_path, REPLAY), environ={})

    assert settings == Settings(FeedSettings("replay"), ReplaySettings(tmp_path / "bars.csv"))
    assert (settings.replay.speed, settings.desk) == (1.0, DeskSettings("http://127.0.0.1:5000/order", 5.0))


def test_the_environment_wins_over_the_file(tmp_path):
    url     = "http://127.0.0.1:5001/order"
    environ = {"SIGNAL_REPLAY_SPEED": "60", "SIGNAL_DESK_URL": url, "SIGNAL_DESK_TIMEOUT": "2"}

    settings = load_settings(write_config(tmp_path, REPLAY + "speed = 10\n"), environ=environ)

    assert (settings.replay, settings.desk) == (ReplaySettings(tmp_path / "bars.csv", 60.0), DeskSettings(url, 2.0))


def test_works_from_the_environment_alone(tmp_path):
    environ = {"SIGNAL_FEED_KIND": "replay", "SIGNAL_REPLAY_PATH": "bars.csv"}

    assert load_settings(tmp_path / "none.toml", environ=environ).replay.path == tmp_path / "bars.csv"


def test_reads_the_mt5_settings(tmp_path):
    text = MT5 + 'path = "C:/MT5/terminal64.exe"\nserver_utc_offset = 2\ngrace = 1.5\n'

    settings = load_settings(write_config(tmp_path, text), environ={"SIGNAL_MT5_SERVER_UTC_OFFSET": "3"})

    assert settings.mt5 == Mt5Settings("GOLD#", "C:/MT5/terminal64.exe", server_utc_offset=3.0, grace=1.5)


def test_reads_the_bybit_symbol_from_the_environment(tmp_path):
    environ = {"SIGNAL_FEED_KIND": "bybit", "SIGNAL_BYBIT_SYMBOL": "ETHUSDT"}

    assert load_settings(tmp_path / "none.toml", environ=environ).bybit == BybitSettings("ETHUSDT")


@pytest.mark.parametrize(
    ("text", "message"),
    [
        ("",                                    r"feed.kind \(SIGNAL_FEED_KIND\) must be one of replay, mt5, bybit"),
        ('[feed]\nkind = "kafka"\n',            r"feed.kind \(SIGNAL_FEED_KIND\) must be one of replay, mt5, bybit"),
        ('[feed]\nkind = "replay"\n',           r"The replay feed needs replay.path \(SIGNAL_REPLAY_PATH\)"),
        ('[feed]\nkind = "mt5"\n',              r"The mt5 feed needs mt5.symbol \(SIGNAL_MT5_SYMBOL\)"),
        ('[feed]\nkind = "bybit"\n',            r"The bybit feed needs bybit.symbol \(SIGNAL_BYBIT_SYMBOL\)"),
        (REPLAY + "speed = -1\n",               r"replay.speed \(SIGNAL_REPLAY_SPEED\) must be zero or positive"),
        (REPLAY + 'speed = "fast"\n',           r"replay.speed \(SIGNAL_REPLAY_SPEED\) must be a number"),
        (REPLAY + "[desk]\ntimeout = 0\n",      r"desk.timeout \(SIGNAL_DESK_TIMEOUT\) must be a positive number"),
        (MT5 + "grace = -1\n",                  r"mt5.grace \(SIGNAL_MT5_GRACE\) must be zero or positive"),
        (MT5 + "grase = 1\n",                   r"unknown keys mt5.grase"),
        (REPLAY + "[broker]\nname = 1\n",       r"unknown table broker"),
    ],
    ids=[
        "no feed", "unknown feed", "replay without a file", "mt5 without a symbol", "bybit without a symbol",
        "negative speed",
        "speed not a number", "no timeout", "negative grace", "misspelt key", "unknown table",
    ],
)
def test_mistakes_are_reported_with_the_file_and_the_setting(tmp_path, text, message):
    with pytest.raises(ValueError, match=f"config.toml: {message}"):
        load_settings(write_config(tmp_path, text), environ={})
