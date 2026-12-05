from concurrent.futures import ThreadPoolExecutor

import pytest

from fake_mt5 import FakeMt5
from trading_desk.__main__ import build
from trading_desk.settings import Settings
from trading_desk.strategies import load_strategies

ASK = FakeMt5.ASK
BID = FakeMt5.BID


def bull_exit(percent):
    return ASK * (1 + percent * 0.01)


def bull_stop(percent):
    return ASK * (1 - percent * 0.01)


def bear_exit(percent):
    return BID * (1 - percent * 0.01)


def bear_stop(percent):
    return BID * (1 + percent * 0.01)


def buy(strategy, volume, exit=0.0, stop=0.0):
    return ("open", "BUY", volume, round(exit, 6), round(stop, 6), strategy)


def sell(strategy, volume, exit=0.0, stop=0.0):
    return ("open", "SELL", volume, round(exit, 6), round(stop, 6), strategy)


def close(ticket):
    return ("close", ticket)


def summarize(mt5):
    orders = []

    for request in mt5.requests:
        if "position" in request:
            orders.append(close(request["position"]))
        else:
            side = "BUY" if request["type"] == mt5.ORDER_TYPE_BUY else "SELL"
            exit, stop = round(request["tp"], 6), round(request["sl"], 6)
            orders.append(("open", side, request["volume"], exit, stop, request["comment"]))

    return orders


SCENARIOS = [
    (
        "BOH",
        "BUY",
        [],
        [
            buy("BOH", 2.6, bull_exit(0.5), bull_stop(1.0)),
            buy("BOH", 2.6, bull_exit(1.0), bull_stop(1.0)),
            buy("BOH", 2.6, 0.0, bull_stop(1.0)),
        ],
    ),
    ("BOH",     "BUY",          [("BOH", "BUY")],                                   []),
    ("BOH",     "SELL",         [],                                                 []),
    ("BOH",     "CLOSE",        [("BOH", "BUY"), ("BOH", "BUY"), ("MALC", "BUY")],  [close(100), close(101)]),

    (
        "MALC",
        "BUY",
        [("MALC", "SELL")],
        [close(100), buy("MALC", 2.0, bull_exit(5.0), bull_stop(2.0))],
    ),
    (
        "MALC",
        "SELL",
        [],
        [sell("MALC", 2.0, bear_exit(5.0), bear_stop(2.0))],
    ),
    ("MALC",    "BUY",          [("MALC", "BUY")],                      []),
    ("MALC",    "CLOSE_BUY",    [("MALC", "BUY"), ("MALC", "SELL")],    [close(100)]),
    ("MALC",    "CLOSE_SELL",   [("MALC", "BUY"), ("MALC", "SELL")],    [close(101)]),
    ("MALC",    "CLOSE",        [("MALC", "BUY")],                      []),

    ("RSD",     "BUY",          [],                                 [buy("RSD", 1.0)] * 2),
    ("RSD",     "PARTIAL_BUY",  [("RSD", "BUY"), ("RSD", "BUY")],   [close(100)]),
    ("RSD",     "PARTIAL_BUY",  [("RSD", "BUY")],                   []),
    ("RSD",     "PARTIAL_BUY",  [("RSD", "SELL"), ("RSD", "BUY")],  []),
    ("RSD",     "CLOSE_BUY",    [("RSD", "BUY"), ("RSD", "BUY")],   [close(100), close(101)]),

    ("SRS",     "BUY",          [("SRS", "SELL")],                  [close(100), buy("SRS", 1.0)]),
    ("SRS",     "SELL",         [("SRS", "BUY")],                   [close(100), sell("SRS", 1.0)]),
    ("SRS",     "CLOSE",        [("SRS", "BUY"), ("SRS", "SELL")],  [close(100), close(101)]),
    ("SRS",     "CLOSE_BUY",    [("SRS", "BUY"), ("SRS", "SELL")],  [close(100)]),
    ("SRS",     "CLOSE_SELL",   [("SRS", "BUY"), ("SRS", "SELL")],  [close(101)]),

    ("NOPE",    "BUY",          [],     []),
]


@pytest.mark.parametrize(("strategy", "direction", "held", "expected"), SCENARIOS)
def test_signal_sends_expected_orders(mt5, send, strategy, direction, held, expected):
    for comment, side in held:
        mt5.hold(comment, side)

    reply = send(strategy, direction)

    assert reply == f"Strategy: {strategy} | Direction: {direction} "
    assert summarize(mt5) == expected


def test_orders_use_configured_symbol_and_ioc_filling(mt5, send):
    mt5.hold("SRS", "SELL")

    send("SRS", "BUY")

    assert [r["symbol"] for r in mt5.requests] == ["XAUUSD", "XAUUSD"]
    assert [r["type_filling"] for r in mt5.requests] == [mt5.ORDER_FILLING_IOC] * 2


def test_entries_that_arrive_together_open_one_position(mt5, client):
    mt5.delay = 0.05

    def post(_):
        return client.post("/order", json={"Strategy": "RSB", "Direction": "BUY", "Price": ASK}).status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        statuses = list(pool.map(post, range(2)))

    assert statuses == [200, 200]
    assert summarize(mt5) == [buy("RSB", 1.0)]


def test_symbol_missing_from_market_watch_is_added_at_start(mt5):
    mt5.symbol_shown = False

    build(Settings(account=1, server="S", symbol="XAUUSD"), load_strategies(), mt5)

    assert mt5.selected == [("XAUUSD", True)]


def test_symbol_unknown_to_the_terminal_stops_the_desk_at_start(mt5):
    mt5.symbol_known = False

    with pytest.raises(LookupError, match="Symbol XAUUSD not found"):
        build(Settings(account=1, server="S", symbol="XAUUSD"), load_strategies(), mt5)


def test_symbol_hidden_after_start_is_added_again_before_the_order(mt5, send):
    mt5.symbol_shown = False

    send("SRS", "BUY")

    assert mt5.selected == [("XAUUSD", True)]
    assert summarize(mt5) == [buy("SRS", 1.0)]


def test_symbol_shown_in_market_watch_is_left_as_it_is(mt5, send):
    send("SRS", "BUY")

    assert mt5.selected == []


def test_symbol_unknown_after_start_returns_500_without_an_order(mt5, client):
    mt5.symbol_known = False

    response = client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": ASK})

    assert response.status_code == 500
    assert mt5.requests == []


def test_logs_in_with_account_and_server(mt5, send):
    assert mt5.logins == [((12345678,), {"server": "Test-Server"})]


def test_close_sends_the_opposite_order_type(mt5, send):
    mt5.hold("SRS", "BUY")
    mt5.hold("SRS", "SELL")

    send("SRS", "CLOSE")

    assert [(r["position"], r["type"]) for r in mt5.requests] == [(100, mt5.ORDER_TYPE_SELL), (101, mt5.ORDER_TYPE_BUY)]


def test_orders_use_the_configured_filling_mode(mt5):
    settings    = Settings(account=12345678, server="S", symbol="XAUUSD", filling_mode="FOK")
    client      = build(settings, load_strategies(), mt5).test_client()
    client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": ASK})

    assert [r["type_filling"] for r in mt5.requests] == [mt5.ORDER_FILLING_FOK]


def test_logs_do_not_reveal_the_account(mt5, caplog):
    caplog.set_level("DEBUG")
    settings = Settings(account=12345678, server="Test-Server", symbol="XAUUSD")

    client = build(settings, load_strategies(), mt5).test_client()
    client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": ASK})

    assert caplog.records
    assert "12345678" not in caplog.text
    assert "Test-Server" not in caplog.text


def test_entry_is_skipped_when_the_signal_price_is_too_far(mt5, send, caplog):
    mt5.hold("MALC", "SELL")

    send("MALC", "BUY", price=ASK * 1.001)

    assert mt5.requests == []
    assert "Skipped MALC BUY: 0.1000% from broker price 2000.5, limit 0.01%" in caplog.text


def test_entry_within_the_price_limit_is_sent(mt5, send):
    send("SRS", "BUY", price=ASK * 1.00009)

    assert summarize(mt5) == [buy("SRS", 1.0)]


def test_sell_entry_is_compared_with_the_bid(mt5, send):
    send("MALC", "SELL", price=ASK)

    assert mt5.requests == []


@pytest.mark.parametrize("price", [None, "", "abc", 0, -1, True])
def test_entry_without_a_valid_price_is_skipped(mt5, client, price):
    payload = {"Strategy": "SRS", "Direction": "BUY"}

    if price is not None:
        payload["Price"] = price

    client.post("/order", json=payload)

    assert mt5.requests == []


@pytest.mark.parametrize("price", ["NaN", "nan", "inf", "-Infinity", "1e400"])
def test_entry_with_a_price_that_is_not_finite_is_skipped(mt5, client, caplog, price):
    client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": price})

    assert mt5.requests == []
    assert "Skipped SRS BUY: the signal has no price" in caplog.text


@pytest.mark.parametrize("literal", ["NaN", "Infinity", "-Infinity", "1e400"])
def test_entry_with_a_json_number_that_is_not_finite_is_skipped(mt5, client, caplog, literal):
    body = f'{{"Strategy": "SRS", "Direction": "BUY", "Price": {literal}}}'

    response = client.post("/order", data=body, content_type="application/json")

    assert response.status_code == 200
    assert mt5.requests == []
    assert "Skipped SRS BUY: the signal has no price" in caplog.text


def test_entry_with_a_json_integer_too_large_for_a_float_is_skipped(mt5, client, caplog):
    body = '{"Strategy": "SRS", "Direction": "BUY", "Price": 1' + "0" * 400 + "}"

    response = client.post("/order", data=body, content_type="application/json")

    assert response.status_code == 200
    assert mt5.requests == []
    assert "Skipped SRS BUY: the signal has no price" in caplog.text


def test_close_runs_without_a_price_check(mt5, client):
    mt5.hold("SRS", "BUY")

    client.post("/order", json={"Strategy": "SRS", "Direction": "CLOSE_BUY"})

    assert summarize(mt5) == [close(100)]


def test_price_given_as_text_is_accepted(mt5, client):
    client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": str(ASK)})

    assert summarize(mt5) == [buy("SRS", 1.0)]


def test_price_limit_comes_from_the_settings(mt5):
    settings    = Settings(account=12345678, server="S", symbol="XAUUSD", max_price_deviation=0.5)
    client      = build(settings, load_strategies(), mt5).test_client()

    client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": ASK * 1.004})

    assert summarize(mt5) == [buy("SRS", 1.0)]


def test_entry_is_skipped_and_logged_when_the_side_is_already_open(mt5, send, caplog):
    mt5.hold("SRS", "BUY")

    send("SRS", "BUY")

    assert mt5.requests == []
    assert "Skipped SRS BUY: a BUY position is already open" in caplog.text


def test_close_with_nothing_to_close_is_logged(mt5, send, caplog):
    caplog.set_level("INFO")

    send("SRS", "CLOSE_BUY")

    assert mt5.requests == []
    assert "Nothing to close for SRS CLOSE_BUY" in caplog.text


def test_filled_orders_are_logged_in_one_short_line(mt5, send, caplog):
    caplog.set_level("INFO")
    mt5.hold("SRS", "SELL")

    send("SRS", "BUY")

    assert "Closed SRS SELL 1.0 at 2000.50" in caplog.text
    assert "Opened SRS BUY 1.0 at 2000.50" in caplog.text
    assert "OrderSendResult" not in caplog.text and "request=" not in caplog.text


def test_fill_price_is_logged_with_the_digits_of_the_symbol(mt5, send, caplog):
    caplog.set_level("INFO")
    mt5.BID, mt5.ASK, mt5.DIGITS = 1.0907, 1.0907499999999999, 5

    send("SRS", "BUY", price=mt5.ASK)

    assert "Opened SRS BUY 1.0 at 1.09075" in caplog.text


def test_received_signal_is_logged_with_its_price(mt5, send, caplog):
    caplog.set_level("INFO")

    send("SRS", "BUY", price=ASK)

    assert f"Received SRS BUY at {ASK}" in caplog.text
