import logging
import threading
from collections.abc import Iterable
from typing import Protocol

from trading_desk.broker import Position, Quote, Side
from trading_desk.strategies import Strategy

log = logging.getLogger(__name__)


class Broker(Protocol):
    def positions(self, comment: str) -> list[Position]: ...

    def quote(self) -> Quote: ...

    def open(self, comment: str, side: Side, volume: float, take_profit: float, stop_loss: float) -> None: ...

    def close(self, position: Position) -> None: ...

    def health_issue(self) -> str | None: ...


def take_profit_price(quote: Quote, side: Side, percent: float) -> float:
    if not percent:
        return 0.0

    return quote.ask * (1 + percent / 100) if side is Side.BUY else quote.bid * (1 - percent / 100)


def stop_loss_price(quote: Quote, side: Side, percent: float) -> float:
    if not percent:
        return 0.0

    return quote.ask * (1 - percent / 100) if side is Side.BUY else quote.bid * (1 + percent / 100)


def price_deviation(price: float, reference: float) -> float:
    return abs(price - reference) / reference * 100


class TradingDesk:
    def __init__(self, broker: Broker, strategies: dict[str, Strategy], max_price_deviation: float = 0.01):
        self.broker = broker
        self.strategies = strategies
        self.max_price_deviation = max_price_deviation
        # The server handles requests on several threads. One signal at a time keeps two entries from
        # both finding no open position and both opening one.
        self._lock = threading.Lock()

    def handle(self, name: str, direction: str, price: float | None = None) -> None:
        with self._lock:
            self._handle(name, direction, price)

    def _handle(self, name: str, direction: str, price: float | None) -> None:
        strategy = self.strategies.get(name)

        if strategy is None:
            log.warning("Unknown strategy %s", name)
        elif direction in strategy.sides:
            self._enter(strategy, Side(direction), price)
        elif direction in strategy.closes:
            self._close(strategy, direction)
        else:
            log.warning("Strategy %s ignores %s", name, direction)

    def _enter(self, strategy: Strategy, side: Side, price: float | None) -> None:
        held = self.broker.positions(strategy.name)

        if any(p.side is side for p in held):
            log.warning("Skipped %s %s: a %s position is already open", strategy.name, side, side)
            return

        quote = self.broker.quote()

        if not self._is_price_close(strategy, side, price, quote.price(side)):
            return

        if strategy.reverses:
            self._close_positions(p for p in held if p.side is side.opposite)

        stop_loss = stop_loss_price(quote, side, strategy.stop_loss)

        for percent in strategy.take_profits:
            take_profit = take_profit_price(quote, side, percent)
            self.broker.open(strategy.name, side, strategy.volume, take_profit, stop_loss)

    def _close(self, strategy: Strategy, direction: str) -> None:
        held = self.broker.positions(strategy.name)
        buys = [p for p in held if p.side is Side.BUY]

        match direction:
            case "CLOSE":
                targets = held
            case "CLOSE_BUY":
                targets = buys
            case "CLOSE_SELL":
                targets = [p for p in held if p.side is Side.SELL]
            case "PARTIAL_BUY" if len(buys) >= 2:
                targets = buys[:1]
            case _:
                targets = []

        if not targets:
            log.info("Nothing to close for %s %s", strategy.name, direction)

        self._close_positions(targets)

    def _is_price_close(self, strategy: Strategy, side: Side, price: float | None, reference: float) -> bool:
        if price is None or price <= 0:
            log.warning("Skipped %s %s: the signal has no price", strategy.name, side)
            return False

        deviation = price_deviation(price, reference)

        if deviation > self.max_price_deviation:
            log.warning(
                "Skipped %s %s: %.4f%% from broker price %s, limit %s%%",
                strategy.name,
                side,
                deviation,
                reference,
                self.max_price_deviation,
            )
            return False

        return True

    def _close_positions(self, positions: Iterable[Position]) -> None:
        for position in positions:
            self.broker.close(position)
