import json
from pathlib import Path

import pytest

CONTRACT = Path(__file__).resolve().parents[2] / "contract" / "signals.json"
CASES = [case for case in json.loads(CONTRACT.read_text(encoding="utf-8")) if case["request"] is not None]


def describe(mt5):
    orders = []

    for request in mt5.requests:
        if "position" in request:
            orders.append({"action": "close", "ticket": request["position"]})
        else:
            orders.append(
                {
                    "action":       "open",
                    "side":         "BUY" if request["type"] == mt5.ORDER_TYPE_BUY else "SELL",
                    "volume":       request["volume"],
                    "take_profit":  round(request["tp"], 6),
                    "stop_loss":    round(request["sl"], 6),
                    "strategy":     request["comment"],
                }
            )

    return orders


@pytest.mark.parametrize("case", CASES, ids=[case["name"] for case in CASES])
def test_request_from_the_relay_gives_the_agreed_orders(mt5, client, case):
    for position in case["held"]:
        mt5.hold(position["strategy"], position["side"])

    response = client.post("/order", json=case["request"])

    assert response.status_code == 200
    assert describe(mt5) == case["orders"]
