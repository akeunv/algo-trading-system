import pytest


@pytest.mark.parametrize("payload", [{}, {"Strategy": "BOH"}, {"Direction": "BUY"}])
def test_rejects_json_without_strategy_and_direction(mt5, client, payload):
    response = client.post("/order", json=payload)

    assert response.status_code == 400
    assert mt5.requests == []


def test_rejects_body_that_is_not_json(mt5, client):
    response = client.post("/order", data="BOH BUY")

    assert response.status_code == 400
    assert mt5.requests == []


def test_health_is_ok_when_terminal_is_connected_and_logged_in(client):
    response = client.get("/health")

    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


@pytest.mark.parametrize(
    ("connected", "logged_in", "reason"),
    [(False, True, "terminal disconnected"), (True, False, "not logged in")],
)
def test_health_reports_why_the_desk_cannot_trade(mt5, client, connected, logged_in, reason):
    mt5.connected = connected
    mt5.logged_in = logged_in

    response = client.get("/health")

    assert response.status_code == 503
    assert response.get_json() == {"status": "unavailable", "reason": reason}


def test_health_reports_when_algo_trading_is_disabled(mt5, client):
    mt5.trade_allowed = False

    response = client.get("/health")

    assert response.status_code == 503
    assert response.get_json() == {"status": "unavailable", "reason": "algo trading disabled"}


def test_health_does_not_reveal_the_account(client):
    body = client.get("/health").get_data(as_text=True)

    assert "12345678" not in body
    assert "Test-Server" not in body
