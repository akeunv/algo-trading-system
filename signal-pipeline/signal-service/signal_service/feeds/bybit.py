"""Candles from Bybit's public spot market data, with no account and no key.

The REST kline endpoint gives the bars so far, and the public WebSocket gives each bar as it closes.
Bybit marks a closed bar itself (confirm is true) and keeps its times in UTC, so the feed needs no
clock of its own to judge a close. When bars are missing, after a break or a gap in the stream, the
feed asks the REST endpoint for the newest bars again. A stretch without bars is kept as it is.

The feed only reads. It keeps Bybit's limits: a ping every 20 seconds, waits that grow after each
failed connection, and ten minutes of quiet after a 403 answer. It names itself honestly in the
User-Agent header, and it does not measure Bybit or pass its data on.

The HTTP request and the WebSocket client are passed in, so this module and its tests run without
the websockets package and without a network.
"""

import json
import logging
import time
from collections.abc import Callable, Iterator
from datetime import UTC, datetime, timedelta
from typing import Any, Protocol
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from signal_service.core.bars import Bar, Interval

log = logging.getLogger(__name__)

REST_URL = "https://api.bybit.com/v5/market/kline"
STREAM_URL = "wss://stream.bybit.com/v5/public/spot"
USER_AGENT = "signal-service/1.0.0"

INTERVALS = {
    Interval.M1: "1",
    Interval.M5: "5",
    Interval.M15: "15",
    Interval.M30: "30",
    Interval.H1: "60",
    Interval.H4: "240",
    Interval.D1: "D",
}

MOST_PER_REQUEST = 1000
PING_SECONDS = 20.0
LONGEST_WAIT = 60.0
BLOCKED_WAIT = 600.0


class Socket(Protocol):
    def send(self, text: str) -> None: ...

    def recv(self, timeout: float) -> str: ...

    def close(self) -> None: ...


Get = Callable[[str], dict[str, Any]]
Connect = Callable[[str], Socket]


class BybitFeed:
    """The closed bars of one Bybit spot symbol at one interval.

    Each REST request asks for `lookback` bars: the most that a strategy of this feed needs, plus one
    for the bar that is still forming. That is enough to fill the bar window again after any break.
    `beat` is called before each wait for a stream message, which ends within the ping interval.
    """

    def __init__(
        self,
        symbol: str,
        interval: Interval,
        lookback: int,
        get: Get | None = None,
        connect: Connect | None = None,
        sleep: Callable[[float], None] = time.sleep,
        monotonic: Callable[[], float] = time.monotonic,
        beat: Callable[[], None] = lambda: None,
    ):
        self.interval = interval
        self._symbol = symbol
        self._lookback = min(lookback, MOST_PER_REQUEST)
        self._get = get or _get
        self._connect = connect or _connect
        self._sleep = sleep
        self._monotonic = monotonic
        self._beat = beat
        self._topic = f"kline.{INTERVALS[interval]}.{symbol}"
        self._last: datetime | None = None
        self._exchange_ms: int | None = None
        self._seen_at = 0.0

    def history(self, count: int) -> list[Bar]:
        bars = self._fetch()[-count:] if count else []

        if bars:
            self._last = bars[-1].open_time

        return bars

    def closed_bars(self) -> Iterator[Bar]:
        if self._last is None:
            already = self._fetch()
            self._last = already[-1].open_time if already else None

        wait = 1.0

        while True:
            try:
                socket = self._connect(STREAM_URL)
            except OSError as error:
                wait = self._wait_after(error, wait)
                continue

            try:
                socket.send(json.dumps({"op": "subscribe", "args": [self._topic]}))
                yield from self._catch_up()
                wait = 1.0
                yield from self._stream(socket)
            except OSError as error:
                wait = self._wait_after(error, wait)
            finally:
                socket.close()

    def clock(self) -> datetime:
        """Bybit's time: the newest time it sent, moved on by the time that passed here since then."""
        if self._exchange_ms is None:
            raise RuntimeError("Bybit has not told the time yet")

        elapsed = self._monotonic() - self._seen_at
        return datetime.fromtimestamp(self._exchange_ms / 1000, UTC) + timedelta(seconds=elapsed)

    def _stream(self, socket: Socket) -> Iterator[Bar]:
        last_ping = self._monotonic()

        while True:
            self._beat()

            if self._monotonic() - last_ping >= PING_SECONDS:
                socket.send(json.dumps({"op": "ping"}))
                last_ping = self._monotonic()

            try:
                message = json.loads(socket.recv(timeout=PING_SECONDS))
            except TimeoutError:
                continue

            if "ts" in message:
                self._note_time(message["ts"])

            if message.get("topic") != self._topic:
                continue

            for row in message["data"]:
                if row["confirm"]:
                    yield from self._closed(
                        _bar(row["start"], row["open"], row["high"], row["low"], row["close"], row["volume"])
                    )

    def _closed(self, bar: Bar) -> Iterator[Bar]:
        if self._last is not None and bar.open_time <= self._last:
            return

        if self._last is not None and bar.open_time - self._last > self.interval.duration:
            yield from self._catch_up()

            if bar.open_time <= self._last:
                return

        self._last = bar.open_time
        yield bar

    def _catch_up(self) -> Iterator[Bar]:
        closed = self._fetch()
        new = [bar for bar in closed if self._last is None or bar.open_time > self._last]

        if new and self._missed_some(closed, new[0]):
            log.warning("Some %s %s bars before %s UTC were missed", self._symbol, self.interval.value, _time(new[0]))

        for bar in new:
            self._last = bar.open_time
            yield bar

    def _missed_some(self, closed: list[Bar], first_new: Bar) -> bool:
        """Whether the break was longer than one request reaches back, so older bars stayed out."""
        return (
            self._last is not None
            and first_new is closed[0]
            and len(closed) >= self._lookback - 1
            and first_new.open_time - self._last > self.interval.duration
        )

    def _fetch(self) -> list[Bar]:
        """The closed bars among the newest ones, oldest first, judged by the time in Bybit's answer."""
        query = {"category": "spot", "symbol": self._symbol, "interval": INTERVALS[self.interval]}
        url = f"{REST_URL}?{urlencode({**query, 'limit': self._lookback})}"

        while True:
            try:
                body = self._get(url)
                break
            except HTTPError as error:
                if error.code != 403:
                    raise

                log.warning("Bybit refused the request (403); waiting %.0f s as it asks", BLOCKED_WAIT)
                self._sleep(BLOCKED_WAIT)

        if body.get("retCode") != 0:
            raise OSError(f"Bybit answered {body.get('retCode')}: {body.get('retMsg')}")

        self._note_time(int(body["time"]))
        step = int(self.interval.duration.total_seconds() * 1000)
        rows = [row for row in reversed(body["result"]["list"]) if int(row[0]) + step <= int(body["time"])]

        return [_bar(*row[:6]) for row in rows]

    def _note_time(self, exchange_ms: int) -> None:
        self._exchange_ms = int(exchange_ms)
        self._seen_at = self._monotonic()

    def _wait_after(self, error: OSError, wait: float) -> float:
        log.warning("Lost Bybit (%s); connecting again in %.0f s", error, wait)
        self._sleep(wait)
        return min(wait * 2, LONGEST_WAIT)


def _bar(start: Any, open_: Any, high: Any, low: Any, close: Any, volume: Any) -> Bar:
    open_time = datetime.fromtimestamp(int(start) / 1000, UTC)
    return Bar(open_time, float(open_), float(high), float(low), float(close), float(volume))


def _time(bar: Bar) -> str:
    return f"{bar.open_time:%H:%M}"


def _get(url: str) -> dict[str, Any]:
    with urlopen(Request(url, headers={"User-Agent": USER_AGENT}), timeout=10) as response:
        body: dict[str, Any] = json.load(response)

    return body


def _connect(url: str) -> Socket:
    """Opens the public WebSocket. Its closing errors come out as ConnectionError, like the others."""
    from websockets.exceptions import WebSocketException
    from websockets.sync.client import connect

    try:
        connection = connect(url, user_agent_header=USER_AGENT, open_timeout=10)
    except WebSocketException as error:
        raise ConnectionError(str(error)) from None

    return _Socket(connection, WebSocketException)


class _Socket:
    def __init__(self, connection: Any, closed: type[Exception]):
        self._connection = connection
        self._closed = closed

    def send(self, text: str) -> None:
        try:
            self._connection.send(text)
        except self._closed as error:
            raise ConnectionError(str(error)) from None

    def recv(self, timeout: float) -> str:
        try:
            text: str = self._connection.recv(timeout=timeout)
        except self._closed as error:
            raise ConnectionError(str(error)) from None

        return text

    def close(self) -> None:
        self._connection.close()
