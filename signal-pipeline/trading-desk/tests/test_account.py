import pytest

from fake_mt5 import FakeMt5

OTHER_ACCOUNT = 87654321


def test_health_reports_a_terminal_signed_in_to_another_account(mt5, client):
    mt5.account = OTHER_ACCOUNT

    response = client.get("/health")

    assert response.status_code == 503
    assert response.get_json() == {"status": "unavailable", "reason": "signed in to another account"}


def test_health_is_ok_again_when_the_terminal_is_back_on_the_account(mt5, client):
    mt5.account = OTHER_ACCOUNT
    client.get("/health")
    mt5.account = 12345678

    assert client.get("/health").get_json() == {"status": "ok"}


def test_no_entry_is_sent_while_the_terminal_is_on_another_account(mt5, client):
    mt5.account = OTHER_ACCOUNT

    response = client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": FakeMt5.ASK})

    assert response.status_code == 500
    assert mt5.requests == []
    assert "positions_get" not in mt5.events


@pytest.mark.parametrize(
    ("connected", "trade_allowed", "reason"),
    [(False, True, "terminal disconnected"), (True, False, "signed in to another account")],
)
def test_health_reasons_come_in_order_with_another_account(mt5, client, connected, trade_allowed, reason):
    mt5.account, mt5.connected, mt5.trade_allowed = OTHER_ACCOUNT, connected, trade_allowed

    assert client.get("/health").get_json()["reason"] == reason


def test_no_close_is_sent_while_the_terminal_is_on_another_account(mt5, client):
    mt5.hold("SRS", "BUY")
    mt5.account = OTHER_ACCOUNT

    response = client.post("/order", json={"Strategy": "SRS", "Direction": "CLOSE_BUY"})

    assert response.status_code == 500
    assert mt5.requests == []
    assert "positions_get" not in mt5.events


@pytest.mark.parametrize(
    "payload",
    [
        {"Strategy": "SRS", "Direction": "BUY", "Price": FakeMt5.ASK},
        {"Strategy": "SRS", "Direction": "CLOSE_BUY"},
    ],
)
def test_no_order_is_sent_when_the_account_changes_after_the_positions_are_read(
    mt5, client, caplog, monkeypatch, payload
):
    mt5.hold("SRS", "SELL" if payload["Direction"] == "BUY" else "BUY")
    read = mt5.positions_get

    def read_then_switch(symbol=None):
        held = read(symbol)
        mt5.account = OTHER_ACCOUNT
        return held

    monkeypatch.setattr(mt5, "positions_get", read_then_switch)

    response = client.post("/order", json=payload)

    assert response.status_code == 500
    assert mt5.requests == []
    assert "another account than the desk's settings name" in caplog.text


def test_entries_are_sent_again_when_the_terminal_is_back_on_the_account(mt5, client):
    mt5.account = OTHER_ACCOUNT
    client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": FakeMt5.ASK})
    mt5.account = 12345678

    response = client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": FakeMt5.ASK})

    assert response.status_code == 200
    assert len(mt5.requests) == 1


def test_the_account_check_names_no_account(mt5, client, caplog):
    caplog.set_level("DEBUG")
    mt5.account = OTHER_ACCOUNT

    body = client.post("/order", json={"Strategy": "SRS", "Direction": "BUY", "Price": FakeMt5.ASK}).get_data(
        as_text=True
    )
    body += client.get("/health").get_data(as_text=True)

    assert "another account than the desk's settings name" in caplog.text
    assert str(OTHER_ACCOUNT) not in caplog.text + body
    assert "12345678" not in caplog.text + body


ENTRY = {"Strategy": "SRS", "Direction": "BUY", "Price": FakeMt5.ASK}
CLOSE = {"Strategy": "SRS", "Direction": "CLOSE_BUY"}
NO_IPC = (-10004, "No IPC connection")


def hold_for(mt5, payload):
    # An entry of a BUY needs no BUY position, or the desk skips it before any order; a close of
    # the BUY side needs a BUY position to close.
    mt5.hold("SRS", "SELL" if payload["Direction"] == "BUY" else "BUY")


@pytest.mark.parametrize("payload", [ENTRY, CLOSE])
def test_no_order_is_sent_while_the_terminal_gives_no_account_information(mt5, client, caplog, monkeypatch, payload):
    hold_for(mt5, payload)
    mt5.logged_in = False
    # As in the package, the error of account_info is replaced by the next call that succeeds.
    error = [NO_IPC]
    account_info, terminal_info = mt5.account_info, mt5.terminal_info

    def read_account():
        error[0] = NO_IPC
        return account_info()

    def read_terminal():
        info = terminal_info()
        error[0] = (1, "Success")
        return info

    monkeypatch.setattr(mt5, "account_info", read_account)
    monkeypatch.setattr(mt5, "terminal_info", read_terminal)
    monkeypatch.setattr(mt5, "last_error", lambda: error[0])

    response = client.post("/order", json=payload)
    body = response.get_data(as_text=True)

    assert response.status_code == 500
    assert mt5.requests == []
    assert "positions_get" not in mt5.events
    assert "gives no account information: (-10004, 'No IPC connection')" in caplog.text
    assert "12345678" not in caplog.text + body


@pytest.mark.parametrize("payload", [ENTRY, CLOSE])
def test_no_order_is_sent_when_the_account_information_goes_after_the_positions_are_read(
    mt5, client, caplog, monkeypatch, payload
):
    hold_for(mt5, payload)
    read = mt5.positions_get

    def read_then_sign_out(symbol=None):
        held = read(symbol)
        mt5.logged_in = False
        return held

    monkeypatch.setattr(mt5, "positions_get", read_then_sign_out)

    response = client.post("/order", json=payload)

    assert response.status_code == 500
    assert mt5.requests == []
    assert "gives no account information" in caplog.text


def test_no_entry_is_sent_when_the_account_information_goes_after_the_opposite_side_is_closed(
    mt5, client, caplog, monkeypatch
):
    mt5.hold("SRS", "SELL")
    send = mt5.order_send

    def send_then_sign_out(request):
        result = send(request)
        mt5.logged_in = False
        return result

    monkeypatch.setattr(mt5, "order_send", send_then_sign_out)

    response = client.post("/order", json=ENTRY)

    assert response.status_code == 500
    assert [("position" in request) for request in mt5.requests] == [True]
    assert "gives no account information" in caplog.text


def test_entries_are_sent_again_when_the_account_information_comes_back(mt5, client):
    mt5.logged_in = False

    assert client.post("/order", json=ENTRY).status_code == 500
    assert mt5.requests == []

    mt5.logged_in = True

    response = client.post("/order", json=ENTRY)

    assert response.status_code == 200
    assert len(mt5.requests) == 1
