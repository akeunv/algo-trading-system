import pytest

from trading_desk.settings import Settings, load_settings


def write_config(tmp_path, text):
    path = tmp_path / "config.toml"
    path.write_text(text)
    return path


def test_reads_config_file(tmp_path):
    path = write_config(tmp_path, '[mt5]\naccount = 111\nserver = "File"\nsymbol = "XAUUSD"\n[server]\nport = 5001\n')

    assert load_settings(path, environ={}) == Settings(111, "File", "XAUUSD", "IOC", "127.0.0.1", 5001)


def test_environment_overrides_config_file(tmp_path):
    path = write_config(tmp_path, '[mt5]\naccount = 111\nserver = "File"\nsymbol = "XAUUSD"\n')
    environ = {"MT5_ACCOUNT": "222", "MT5_SYMBOL": "GOLD", "TRADING_DESK_PORT": "6000"}

    settings = load_settings(path, environ=environ)

    assert (settings.account, settings.server, settings.symbol, settings.port) == (222, "File", "GOLD", 6000)


def test_secrets_come_from_the_secret_reader(tmp_path):
    vault = {"MT5_ACCOUNT": "333", "MT5_SERVER": "Vault"}

    settings = load_settings(tmp_path / "none.toml", environ={"MT5_SYMBOL": "XAUUSD"}, secrets=vault.get)

    assert (settings.account, settings.server) == (333, "Vault")


def test_missing_required_settings_are_named(tmp_path):
    with pytest.raises(KeyError, match="MT5_ACCOUNT, MT5_SERVER"):
        load_settings(tmp_path / "none.toml", environ={"MT5_SYMBOL": "XAUUSD"})


def test_filling_mode_is_read_and_validated(tmp_path):
    environ = {"MT5_ACCOUNT": "1", "MT5_SERVER": "S", "MT5_SYMBOL": "XAUUSD", "MT5_FILLING_MODE": "fok"}

    assert load_settings(tmp_path / "none.toml", environ=environ).filling_mode == "FOK"

    with pytest.raises(ValueError, match="MT5_FILLING_MODE"):
        load_settings(tmp_path / "none.toml", environ={**environ, "MT5_FILLING_MODE": "ANY"})


def test_price_deviation_is_read_and_validated(tmp_path):
    text = '[mt5]\naccount = 1\nserver = "S"\nsymbol = "XAUUSD"\n[trading]\nmax_price_deviation = 0.05\n'
    path = write_config(tmp_path, text)

    assert load_settings(path, environ={}).max_price_deviation == 0.05
    assert load_settings(path, environ={"TRADING_DESK_MAX_PRICE_DEVIATION": "0.2"}).max_price_deviation == 0.2

    with pytest.raises(ValueError, match="MAX_PRICE_DEVIATION"):
        load_settings(path, environ={"TRADING_DESK_MAX_PRICE_DEVIATION": "0"})
