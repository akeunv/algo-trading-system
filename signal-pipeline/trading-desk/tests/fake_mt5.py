import time
from collections import namedtuple
from types import SimpleNamespace

Result = namedtuple("Result", ["retcode", "price", "request"])


class FakeMt5:
    TRADE_ACTION_DEAL       = 1
    ORDER_TYPE_BUY          = 0
    ORDER_TYPE_SELL         = 1
    POSITION_TYPE_BUY       = 0
    POSITION_TYPE_SELL      = 1
    ORDER_TIME_GTC          = 0
    ORDER_FILLING_FOK       = 0
    ORDER_FILLING_IOC       = 1
    ORDER_FILLING_RETURN    = 2
    TRADE_RETCODE_DONE      = 10009

    BID     = 2000.0
    ASK     = 2000.5
    DIGITS  = 2

    def __init__(self):
        self.positions      = []
        self.requests       = []
        self.logins         = []
        self.next_ticket    = 100
        self.connected      = True
        self.logged_in      = True
        self.trade_allowed  = True
        self.symbol_known   = True
        self.symbol_shown   = True
        self.selected       = []
        self.delay          = 0.0
        # A terminal that has gone answers no terminal information, until initialize reaches one.
        # shutdown closes the connection, as the package does. events records the calls in order.
        self.alive          = True
        self.reachable      = True
        self.login_ok       = True
        self.account        = 12345678
        self.positions_lost = False
        self.initializes    = []
        self.shutdowns      = 0
        self.events         = []

    def hold(self, comment, side, volume=1.0):
        ticket = self.next_ticket
        self.next_ticket += 1
        kind = self.POSITION_TYPE_BUY if side == "BUY" else self.POSITION_TYPE_SELL
        self.positions.append(SimpleNamespace(ticket=ticket, comment=comment, type=kind, volume=volume))
        return ticket

    def initialize(self, *args, **kwargs):
        self.initializes.append((args, kwargs))
        self.events.append("initialize")
        self.alive = self.reachable
        return self.alive

    def login(self, *args, **kwargs):
        self.logins.append((args, kwargs))
        self.events.append("login")
        return self.login_ok

    def last_error(self):
        return (0, "")

    def terminal_info(self):
        if not self.alive:
            return None

        return SimpleNamespace(connected=self.connected, trade_allowed=self.trade_allowed)

    def account_info(self):
        # Like terminal_info, no account information comes from a terminal that has gone.
        return SimpleNamespace(login=self.account) if self.alive and self.logged_in else None

    def shutdown(self):
        self.shutdowns += 1
        self.events.append("shutdown")
        self.alive = False
        return None

    def positions_get(self, symbol=None):
        self.events.append("positions_get")

        if self.positions_lost or not self.alive:
            return None

        positions = tuple(self.positions)
        time.sleep(self.delay)
        return positions

    def symbol_info_tick(self, symbol):
        known = self.alive and self.symbol_known and self.symbol_shown
        return SimpleNamespace(bid=self.BID, ask=self.ASK) if known else None

    def symbol_info(self, symbol):
        known = self.alive and self.symbol_known
        return SimpleNamespace(visible=self.symbol_shown, point=0.01, digits=self.DIGITS) if known else None

    def symbol_select(self, symbol, enable):
        self.selected.append((symbol, enable))
        self.symbol_shown = enable
        return True

    def order_send(self, request):
        self.requests.append(dict(request))
        self.events.append("order_send")

        if "position" in request:
            self.positions = [p for p in self.positions if p.ticket != request["position"]]
        else:
            side = "BUY" if request["type"] == self.ORDER_TYPE_BUY else "SELL"
            self.hold(request["comment"], side, request["volume"])

        RequestRecord = namedtuple("RequestRecord", list(request.keys()))
        return Result(self.TRADE_RETCODE_DONE, request["price"], RequestRecord(**request))
