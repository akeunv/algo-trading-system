import pytest

from fake_mt5 import FakeMt5
from trading_desk.__main__ import build
from trading_desk.settings import Settings
from trading_desk.strategies import load_strategies

BROKER_PRICES = {"BUY": FakeMt5.ASK, "SELL": FakeMt5.BID}


@pytest.fixture
def mt5():
    return FakeMt5()


@pytest.fixture
def client(mt5):
    settings = Settings(account=12345678, server="Test-Server", symbol="XAUUSD")
    return build(settings, load_strategies(), mt5).test_client()


@pytest.fixture
def send(client):
    def post(strategy, direction, price=None):
        price    = BROKER_PRICES.get(direction, FakeMt5.BID) if price is None else price
        response = client.post("/order", json={"Strategy": strategy, "Direction": direction, "Price": price})
        assert response.status_code == 200
        return response.get_data(as_text=True)

    return post
