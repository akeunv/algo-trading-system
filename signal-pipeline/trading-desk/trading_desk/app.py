import logging
import math
from typing import Any

from flask import Flask, request
from flask.typing import ResponseReturnValue

from trading_desk.desk import TradingDesk

log = logging.getLogger(__name__)


def parse_price(value: Any) -> float | None:
    if isinstance(value, bool):
        return None

    try:
        price = float(value)
    except (TypeError, ValueError, OverflowError):
        return None

    # NaN would pass the price check, because every comparison with it is false.
    return price if math.isfinite(price) else None


def create_app(desk: TradingDesk) -> Flask:
    app = Flask(__name__)

    @app.post("/order")
    def order() -> ResponseReturnValue:
        payload = request.get_json(silent=True) or {}
        strategy = payload.get("Strategy")
        direction = payload.get("Direction")

        if not strategy or not direction:
            return "Expected JSON with Strategy and Direction", 400

        price = parse_price(payload.get("Price"))
        log.info("Received %s %s%s", strategy, direction, "" if price is None else f" at {price}")

        desk.handle(strategy, direction, price)

        return f"Strategy: {strategy} | Direction: {direction} "

    @app.get("/health")
    def health() -> ResponseReturnValue:
        issue = desk.broker.health_issue()

        if issue:
            return {"status": "unavailable", "reason": issue}, 503

        return {"status": "ok"}

    return app
