import logging
import threading
from types import SimpleNamespace

import pytest

import trading_desk.broker as broker_module
from fake_mt5 import FakeMt5
from trading_desk.__main__ import build
from trading_desk.broker import Mt5Broker
from trading_desk.desk import TradingDesk
from trading_desk.settings import Settings, load_settings
from trading_desk.strategies import load_strategies

PATH = "C:/Program Files/MetaTrader 5/terminal64.exe"
ACCOUNT = 12345678
CONNECT_AGAIN = ["shutdown", "initialize", "login"]
LOST = ("WARNING", "Lost the MetaTrader 5 terminal; connecting again")
AGAIN = ("INFO", "Connected to MetaTrader 5 again")


@pytest.fixture
def clock(monkeypatch):
    # The time that decides when a failed connection may be tried again, for the broker only.
    now = [1000.0]
    monkeypatch.setattr(broker_module, "time", SimpleNamespace(monotonic=lambda: now[0]))
    return now


def connected_broker(mt5, path=PATH):
    broker = Mt5Broker(mt5, "XAUUSD", path=path)
    broker.connect(ACCOUNT, "Test-Server")
    mt5.events.clear()
    return broker


def lose_terminal(mt5, comes_back=True):
    mt5.alive = False
    mt5.reachable = comes_back


def check_health(broker):
    # The health check starts a new connection in the background; the test waits for it to end.
    issue = broker.health_issue()

    if broker._reconnect_thread is not None:
        broker._reconnect_thread.join(timeout=5)

    return issue


def messages(caplog):
    records = [record for record in caplog.records if record.name == "trading_desk.broker"]
    return [(record.levelname, record.getMessage()) for record in records]


def test_health_answers_at_once_and_connects_again_in_the_background(mt5, caplog):
    broker = connected_broker(mt5)
    lose_terminal(mt5)

    with caplog.at_level(logging.INFO):
        first = check_health(broker)

    assert first == "terminal disconnected"
    assert mt5.events == CONNECT_AGAIN
    assert mt5.logins[-1] == ((ACCOUNT,), {"server": "Test-Server", "timeout": broker_module.TIMEOUT_MS})
    assert broker.health_issue() is None
    assert messages(caplog) == [LOST, AGAIN]


def test_health_checks_during_a_connection_answer_at_once_and_start_one_connection(mt5):
    broker = connected_broker(mt5)
    entered, release = threading.Event(), threading.Event()
    initialize = mt5.initialize

    def slow_initialize(*args, **kwargs):
        entered.set()
        release.wait(timeout=5)
        return initialize(*args, **kwargs)

    mt5.initialize = slow_initialize
    lose_terminal(mt5)

    assert broker.health_issue() == "terminal disconnected"
    assert entered.wait(timeout=5)
    assert broker.health_issue() == "terminal disconnected"
    assert broker.health_issue() == "terminal disconnected"

    release.set()
    broker._reconnect_thread.join(timeout=5)

    assert mt5.events.count("shutdown") == 1
    assert broker.health_issue() is None


def test_health_answers_at_once_while_a_signal_connects_again(mt5):
    broker = connected_broker(mt5)
    entered, release = threading.Event(), threading.Event()
    initialize = mt5.initialize

    def slow_initialize(*args, **kwargs):
        entered.set()
        release.wait(timeout=5)
        return initialize(*args, **kwargs)

    mt5.initialize = slow_initialize
    lose_terminal(mt5)
    signal = threading.Thread(target=broker.positions, args=("BOH",))
    signal.start()
    assert entered.wait(timeout=5)

    assert broker.health_issue() == "terminal disconnected"
    assert broker._reconnect_thread is None

    release.set()
    signal.join(timeout=5)

    assert mt5.events.count("shutdown") == 1
    assert broker.health_issue() is None


def test_a_signal_during_a_background_connection_waits_for_it_and_does_not_connect_again(mt5):
    broker = connected_broker(mt5)
    entered, release = threading.Event(), threading.Event()
    initialize = mt5.initialize
    held = []

    def slow_initialize(*args, **kwargs):
        entered.set()
        release.wait(timeout=5)
        return initialize(*args, **kwargs)

    mt5.initialize = slow_initialize
    mt5.hold("BOH", "BUY")
    lose_terminal(mt5)

    assert broker.health_issue() == "terminal disconnected"
    assert entered.wait(timeout=5)

    signal = threading.Thread(target=lambda: held.extend(broker.positions("BOH")))
    signal.start()
    release.set()
    broker._reconnect_thread.join(timeout=5)
    signal.join(timeout=5)

    assert mt5.events.count("shutdown") == 1
    assert [position.comment for position in held] == ["BOH"]


def test_a_failing_shutdown_after_a_failed_attempt_still_waits(mt5, clock, caplog):
    broker = connected_broker(mt5)
    lose_terminal(mt5, comes_back=False)
    shutdown = mt5.shutdown
    calls = []

    def shutdown_that_fails_after_the_first(*args, **kwargs):
        calls.append(1)

        if len(calls) > 1:
            raise RuntimeError("IPC closed")

        return shutdown(*args, **kwargs)

    mt5.shutdown = shutdown_that_fails_after_the_first

    with caplog.at_level(logging.WARNING):
        check_health(broker)
        check_health(broker)

    assert len(mt5.initializes) == 2
    assert "shutdown failed: RuntimeError: IPC closed" in caplog.text


def test_a_signal_connects_again_before_it_reads_the_positions(mt5):
    broker = connected_broker(mt5)
    desk = TradingDesk(broker, load_strategies())
    lose_terminal(mt5)

    desk.handle("BOH", "BUY", FakeMt5.ASK)

    assert mt5.events[:4] == CONNECT_AGAIN + ["positions_get"]
    assert "order_send" in mt5.events


def test_a_terminal_that_stays_away_is_tried_again_after_the_wait(mt5, clock, caplog):
    broker = connected_broker(mt5)
    lose_terminal(mt5, comes_back=False)

    with caplog.at_level(logging.INFO):
        check_health(broker)
        check_health(broker)
        clock[0] += broker_module.RETRY_SECONDS
        check_health(broker)

    assert len(mt5.initializes) == 1 + 2
    assert mt5.logins == [((ACCOUNT,), {"server": "Test-Server"})]
    assert [level for level, _ in messages(caplog)] == ["WARNING", "WARNING"]
    assert messages(caplog)[1][1].startswith("Could not connect to MetaTrader 5 again: initialize failed")

    mt5.reachable = True
    clock[0] += broker_module.RETRY_SECONDS

    with caplog.at_level(logging.INFO):
        check_health(broker)

    assert broker.health_issue() is None
    assert messages(caplog)[-1] == AGAIN


def test_a_new_problem_is_warned_about_and_a_new_loss_is_logged_again(mt5, clock, caplog):
    broker = connected_broker(mt5)
    lose_terminal(mt5, comes_back=False)

    with caplog.at_level(logging.INFO):
        check_health(broker)
        mt5.reachable, mt5.login_ok = True, False
        clock[0] += broker_module.RETRY_SECONDS
        check_health(broker)
        mt5.login_ok = True
        clock[0] += broker_module.RETRY_SECONDS
        check_health(broker)
        lose_terminal(mt5)
        check_health(broker)

    # Each line by its level and its start, in order.
    logged = [(level, message.split(":")[0]) for level, message in messages(caplog)]
    failures = [message for _, message in messages(caplog) if message.startswith("Could not connect")]

    assert logged == [
        LOST,
        ("WARNING", "Could not connect to MetaTrader 5 again"),
        ("WARNING", "Could not connect to MetaTrader 5 again"),
        AGAIN,
        LOST,
        AGAIN,
    ]
    assert ["initialize failed" in failures[0], "login failed" in failures[1]] == [True, True]


def test_a_signal_without_a_terminal_fails_without_an_order(mt5, clock):
    broker = connected_broker(mt5)
    desk = TradingDesk(broker, load_strategies())
    lose_terminal(mt5, comes_back=False)

    with pytest.raises(LookupError, match="terminal does not answer"):
        desk.handle("BOH", "BUY", FakeMt5.ASK)

    assert mt5.events == CONNECT_AGAIN[:2] + ["shutdown"]

    # Within the wait, a signal does not try again.
    with pytest.raises(LookupError, match="terminal does not answer"):
        desk.handle("BOH", "BUY", FakeMt5.ASK)

    assert len(mt5.initializes) == 2
    assert "order_send" not in mt5.events


def test_a_failed_login_closes_the_connection_and_is_tried_again(mt5, clock):
    broker = connected_broker(mt5)
    lose_terminal(mt5)
    mt5.login_ok = False

    assert check_health(broker) == "terminal disconnected"
    assert mt5.events == CONNECT_AGAIN + ["shutdown"]
    assert broker.health_issue() == "terminal disconnected"

    mt5.login_ok = True
    clock[0] += broker_module.RETRY_SECONDS
    check_health(broker)

    assert broker.health_issue() is None
    assert len(mt5.logins) == 3


@pytest.mark.parametrize(("account", "logged_in"), [(87654321, True), (ACCOUNT, False)])
def test_a_terminal_not_signed_in_to_the_account_is_not_used(mt5, caplog, account, logged_in):
    broker = connected_broker(mt5)
    desk = TradingDesk(broker, load_strategies())
    lose_terminal(mt5)
    mt5.account, mt5.logged_in = account, logged_in

    with caplog.at_level(logging.WARNING), pytest.raises(LookupError, match="terminal does not answer"):
        desk.handle("BOH", "BUY", FakeMt5.ASK)

    assert mt5.events == CONNECT_AGAIN + ["shutdown"]
    assert "order_send" not in mt5.events
    assert "not signed in to the account" in caplog.text
    assert "87654321" not in caplog.text
    assert str(ACCOUNT) not in caplog.text


def test_an_error_while_connecting_is_a_failed_attempt(mt5, clock, caplog):
    broker = connected_broker(mt5)
    lose_terminal(mt5)
    initialize = mt5.initialize

    def broken_initialize(*args, **kwargs):
        raise RuntimeError("IPC timeout")

    mt5.initialize = broken_initialize

    with caplog.at_level(logging.WARNING):
        assert check_health(broker) == "terminal disconnected"

    assert broker._reconnecting is False
    assert "RuntimeError: IPC timeout" in caplog.text

    mt5.initialize = initialize
    check_health(broker)

    assert "login" not in mt5.events

    clock[0] += broker_module.RETRY_SECONDS
    check_health(broker)

    assert broker.health_issue() is None


def test_without_a_path_the_desk_does_not_connect_again(mt5):
    broker = connected_broker(mt5, path=None)
    lose_terminal(mt5)

    assert check_health(broker) == "terminal disconnected"

    with pytest.raises(LookupError, match="terminal does not answer"):
        broker.positions("BOH")

    assert mt5.events == []


def test_a_terminal_without_its_broker_connection_is_not_connected_again(mt5):
    broker = connected_broker(mt5)
    desk = TradingDesk(broker, load_strategies())
    mt5.connected = False

    assert check_health(broker) == "terminal disconnected"
    desk.handle("BOH", "CLOSE", FakeMt5.BID)

    assert "initialize" not in mt5.events
    assert mt5.shutdowns == 0


def test_a_running_terminal_is_not_connected_again(mt5):
    broker = connected_broker(mt5)
    desk = TradingDesk(broker, load_strategies())

    check_health(broker)
    desk.handle("BOH", "BUY", FakeMt5.ASK)

    assert "initialize" not in mt5.events
    assert mt5.shutdowns == 0


def test_positions_that_the_terminal_does_not_answer_stop_the_signal(mt5):
    broker = connected_broker(mt5)
    desk = TradingDesk(broker, load_strategies())
    mt5.positions_lost = True

    with pytest.raises(LookupError, match="No positions for XAUUSD"):
        desk.handle("BOH", "BUY", FakeMt5.ASK)

    assert mt5.requests == []


def test_a_health_check_waits_for_an_order_in_progress_before_it_connects_again(mt5):
    # An order holds the terminal; the health check answers after it, and only then starts the new
    # connection, so the connection never starts in the middle of the order.
    broker = connected_broker(mt5)
    entered, release, answered = threading.Event(), threading.Event(), threading.Event()

    def slow_tick(symbol):
        entered.set()
        release.wait(timeout=5)
        lose_terminal(mt5)
        return None

    mt5.symbol_info_tick = slow_tick
    order = threading.Thread(target=lambda: pytest.raises(LookupError, broker.quote))
    order.start()
    assert entered.wait(timeout=5)

    health = threading.Thread(target=lambda: (check_health(broker), answered.set()))
    health.start()

    assert not answered.wait(timeout=0.2)
    assert "shutdown" not in mt5.events

    release.set()
    order.join(timeout=5)
    health.join(timeout=5)

    assert answered.is_set()
    assert mt5.events == CONNECT_AGAIN


def test_a_background_connection_does_nothing_when_the_terminal_is_back_by_the_time_it_runs(mt5):
    # A signal may connect again between the health check that started the background connection
    # and the moment the background connection gets the lock.
    broker = connected_broker(mt5)
    broker._reconnecting = True

    broker._reconnect_in_background()

    assert mt5.events == []
    assert broker._reconnecting is False


@pytest.mark.parametrize(("path", "expected"), [(None, {}), (PATH, {"path": PATH})])
def test_build_gives_the_terminal_path_at_start(path, expected):
    mt5 = FakeMt5()

    build(Settings(account=ACCOUNT, server="Test-Server", symbol="XAUUSD", path=path), load_strategies(), mt5)

    assert mt5.initializes == [((), expected)]


def test_the_terminal_path_and_the_wait_are_given_on_the_next_connection(mt5):
    broker = connected_broker(mt5)
    lose_terminal(mt5)

    check_health(broker)

    assert mt5.initializes[-1] == ((), {"path": PATH, "timeout": broker_module.TIMEOUT_MS})


def test_the_terminal_path_comes_from_the_file_or_the_environment(tmp_path):
    path = tmp_path / "config.toml"
    path.write_text(f'[mt5]\naccount = 111\nserver = "File"\nsymbol = "XAUUSD"\npath = "{PATH}"\n')
    empty = tmp_path / "empty.toml"
    empty.write_text('[mt5]\naccount = 111\nserver = "File"\nsymbol = "XAUUSD"\npath = ""\n')
    minimal = {"MT5_ACCOUNT": "1", "MT5_SERVER": "S", "MT5_SYMBOL": "X"}

    paths = (
        load_settings(path, environ={}).path,
        load_settings(path, environ={"MT5_PATH": "D:/MT5/terminal64.exe"}).path,
        load_settings(tmp_path / "none.toml", environ=minimal).path,
        load_settings(tmp_path / "none.toml", environ=minimal | {"MT5_PATH": ""}).path,
        load_settings(empty, environ={}).path,
    )

    assert paths == (PATH, "D:/MT5/terminal64.exe", None, None, None)
