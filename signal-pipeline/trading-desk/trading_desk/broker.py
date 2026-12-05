import functools
import logging
import threading
import time
from collections.abc import Callable
from dataclasses import dataclass
from enum import StrEnum
from types import ModuleType
from typing import Any, TypeVar

log = logging.getLogger(__name__)

T = TypeVar("T")

# How long a new connection may wait for the terminal and for the sign-in, in milliseconds, and how
# long to wait after a failed one before the next.
TIMEOUT_MS = 10_000
RETRY_SECONDS = 30


class Side(StrEnum):
    BUY = "BUY"
    SELL = "SELL"

    @property
    def opposite(self) -> "Side":
        return Side.SELL if self is Side.BUY else Side.BUY


@dataclass(frozen=True)
class Position:
    ticket: int
    comment: str
    side: Side
    volume: float


@dataclass(frozen=True)
class Quote:
    bid: float
    ask: float

    def price(self, side: Side) -> float:
        return self.ask if side is Side.BUY else self.bid


def _locked(method: Callable[..., T]) -> Callable[..., T]:
    # One call to the terminal at a time, so that a new connection never starts in the middle of one.
    @functools.wraps(method)
    def call(self: "Mt5Broker", *args: Any, **kwargs: Any) -> T:
        with self._lock:
            return method(self, *args, **kwargs)

    return call


class Mt5Broker:
    def __init__(self, api: ModuleType, symbol: str, filling_mode: str = "IOC", path: str | None = None):
        self.api = api
        self.symbol = symbol
        self.filling = getattr(api, f"ORDER_FILLING_{filling_mode}")
        # Without a path, the package connects to the terminal that runs, or starts the one it finds
        # first, which may be another installed terminal. So the desk connects again to a terminal
        # that has gone only when the path names the terminal.
        self.path = path
        self._account: int | None = None
        self._server: str | None = None
        self._lock = threading.RLock()
        self._reconnecting = False
        self._reconnect_thread: threading.Thread | None = None
        self._lost = False
        self._last_problem: str | None = None
        self._next_attempt = 0.0

    @_locked
    def connect(self, account: int, server: str) -> None:
        self._account = account
        self._server = server

        if not self._initialize():
            raise ConnectionError(f"MetaTrader 5 initialize failed: {self.api.last_error()}")

        if not self.api.login(account, server=server):
            raise ConnectionError(f"MetaTrader 5 login failed: {self.api.last_error()}")

        self._ensure_symbol_visible()
        log.info("Connected to MetaTrader 5")

    def health_issue(self) -> str | None:
        # A health check does not wait for a new connection, which can take seconds, so that the
        # supervisor gets its answer in time: it starts the connection in the background instead.
        if self._reconnecting:
            return "terminal disconnected"

        with self._lock:
            terminal = self.api.terminal_info()

            if terminal is None and self._may_reconnect():
                self._reconnecting = True
                self._reconnect_thread = threading.Thread(target=self._reconnect_in_background, daemon=True)
                self._reconnect_thread.start()

            if terminal is None or not terminal.connected:
                return "terminal disconnected"

            account = self.api.account_info()

            if account is None:
                return "not logged in"

            if self._is_other_account(account):
                return "signed in to another account"

            if not terminal.trade_allowed:
                return "algo trading disabled"

            return None

    @_locked
    def positions(self, comment: str) -> list[Position]:
        # Every signal reads the positions first, so a lost terminal is found here before an order.
        self._reconnect_if_lost()

        self._check_account()
        held = self.api.positions_get(symbol=self.symbol)

        # No positions is an empty tuple; None means the terminal did not answer, and an entry must
        # not be sent on the guess that nothing is held.
        if held is None:
            raise LookupError(f"No positions for {self.symbol}: {self.api.last_error()}")

        return [
            Position(p.ticket, p.comment, self._side_of_position(p.type), p.volume)
            for p in held
            if p.comment == comment
        ]

    @_locked
    def quote(self) -> Quote:
        # The terminal sends no prices for a symbol that is hidden from Market Watch.
        self._ensure_symbol_visible()
        tick = self.api.symbol_info_tick(self.symbol)

        if tick is None:
            raise LookupError(f"No price for {self.symbol}")

        return Quote(tick.bid, tick.ask)

    @_locked
    def open(self, comment: str, side: Side, volume: float, take_profit: float, stop_loss: float) -> None:
        price = self._send(
            {
                "action": self.api.TRADE_ACTION_DEAL,
                "symbol": self.symbol,
                "volume": volume,
                "type": self._order_type(side),
                "price": self.quote().price(side),
                "sl": stop_loss,
                "tp": take_profit,
                "comment": comment,
                "type_time": self.api.ORDER_TIME_GTC,
                "type_filling": self.filling,
            }
        )

        if price is not None:
            log.info("Opened %s %s %s at %s", comment, side, volume, self._format_price(price))

    @_locked
    def close(self, position: Position) -> None:
        closing_side = position.side.opposite

        price = self._send(
            {
                "action": self.api.TRADE_ACTION_DEAL,
                "type": self._order_type(closing_side),
                "symbol": self.symbol,
                "volume": position.volume,
                "position": position.ticket,
                "price": self.quote().price(closing_side),
                "type_time": self.api.ORDER_TIME_GTC,
                "type_filling": self.filling,
            }
        )

        if price is not None:
            log.info(
                "Closed %s %s %s at %s",
                position.comment,
                position.side,
                position.volume,
                self._format_price(price),
            )

    def _check_account(self) -> None:
        # Someone can switch the running terminal to another account, so a signal checks the account
        # before it reads the positions and again before each order. No account information means
        # that the account cannot be checked, so no order is sent then either. The messages name no
        # account.
        account = self.api.account_info()

        if account is None:
            # The error is read first, because the next call to the package replaces it.
            error = self.api.last_error()

            if self.api.terminal_info() is None:
                raise LookupError(f"The MetaTrader 5 terminal does not answer: {error}")

            raise LookupError(f"The terminal gives no account information: {error}")

        if self._is_other_account(account):
            raise LookupError("The terminal is signed in to another account than the desk's settings name")

    def _is_other_account(self, account: Any) -> bool:
        return self._account is not None and account.login != self._account

    def _initialize(self, **options: Any) -> bool:
        connected: bool = self.api.initialize(path=self.path, **options) if self.path else self.api.initialize()
        return connected

    def _may_reconnect(self) -> bool:
        return self.path is not None and self._account is not None and time.monotonic() >= self._next_attempt

    def _reconnect_in_background(self) -> None:
        try:
            with self._lock:
                self._reconnect_if_lost()
        finally:
            self._reconnecting = False

    def _reconnect_if_lost(self) -> None:
        # The package answers no terminal information once the terminal process has gone, and it
        # does not connect to a terminal that starts again, so the desk connects again itself, which
        # starts the terminal from its path. A terminal that runs without its broker connection
        # answers, and is left to reconnect to the broker. The caller holds the lock.
        if not self._may_reconnect() or self.api.terminal_info() is not None:
            return

        if not self._lost:
            log.warning("Lost the MetaTrader 5 terminal; connecting again")
            self._lost = True

        # A connection that a health check started in the background keeps the flag until it ends.
        started_in_background = self._reconnecting
        self._reconnecting = True

        try:
            problem = self._connect_again()
        except Exception as error:
            problem = f"{type(error).__name__}: {error}"
        finally:
            self._reconnecting = started_in_background

        if problem is None:
            self._lost = False
            self._last_problem = None
            log.info("Connected to MetaTrader 5 again")
            return

        # The connection is closed again, so that the next check tries anew, and no order goes to a
        # terminal that is not signed in to the account.
        self._next_attempt = time.monotonic() + RETRY_SECONDS

        try:
            self.api.shutdown()
        except Exception as error:
            problem = f"{problem}; shutdown failed: {type(error).__name__}: {error}"

        if problem != self._last_problem:
            log.warning("Could not connect to MetaTrader 5 again: %s; trying every %d s", problem, RETRY_SECONDS)
            self._last_problem = problem

    def _connect_again(self) -> str | None:
        self.api.shutdown()

        if not self._initialize(timeout=TIMEOUT_MS):
            return f"initialize failed: {self.api.last_error()}"

        if not self.api.login(self._account, server=self._server, timeout=TIMEOUT_MS):
            return f"login failed: {self.api.last_error()}"

        account = self.api.account_info()

        if account is None or account.login != self._account:
            return "the terminal is not signed in to the account"

        return None

    def _send(self, request: dict[str, Any]) -> float | None:
        self._check_account()
        result = self.api.order_send(request)

        if result is None or result.retcode != self.api.TRADE_RETCODE_DONE:
            log.error("Order failed: %s -> %s", request, result)
            return None

        price: float = result.price
        return price

    def _format_price(self, price: float) -> str:
        # The fill price can carry a float error, such as 1.0907499999999999 for 1.09075.
        info = self.api.symbol_info(self.symbol)

        return str(price) if info is None else f"{price:.{info.digits}f}"

    def _ensure_symbol_visible(self) -> None:
        info = self.api.symbol_info(self.symbol)

        if info is None:
            raise LookupError(f"Symbol {self.symbol} not found")

        if not info.visible and not self.api.symbol_select(self.symbol, True):
            raise LookupError(f"Symbol {self.symbol} could not be added to Market Watch")

    def _order_type(self, side: Side) -> int:
        order_type: int = self.api.ORDER_TYPE_BUY if side is Side.BUY else self.api.ORDER_TYPE_SELL
        return order_type

    def _side_of_position(self, position_type: int) -> Side:
        return Side.BUY if position_type == self.api.POSITION_TYPE_BUY else Side.SELL
