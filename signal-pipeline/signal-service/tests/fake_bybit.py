"""A stand-in for Bybit's public REST endpoint and WebSocket, and for the passing of time.

The bars close by the clock. The REST answer holds the bars that have opened, newest first, and the
time of the answer. The WebSocket sends the closed message of each bar a second after it closes,
moving the clock on to that moment. It can drop the connection once, staying away for a while, so
that the bars closed in between come only from the REST endpoint.
"""

import json
from datetime import timedelta
from urllib.parse import parse_qs, urlsplit


class DataEnded(Exception):
    """The test ran past its bars. Not an OSError, so the feed does not take it for a lost link."""


class FakeTime:
    def __init__(self, now, until):
        self.now    = now
        self._until = until

    def __call__(self):
        return self.now

    def monotonic(self):
        return self.now.timestamp()

    def sleep(self, seconds):
        self.move_to(self.now + timedelta(seconds=seconds))

    def move_to(self, moment):
        self.now = moment

        if self.now > self._until:
            raise DataEnded()


class FakeBybit:
    def __init__(self, bars, clock, drop_after=None, away=timedelta(minutes=3), status=0):
        """
        drop_after: the number of closed messages after which the first connection breaks
        away:       how long the feed stays away after the break
        status:     the retCode of every REST answer
        """
        self.urls       = []
        self.sent       = []
        self.connects   = 0
        self._bars      = bars
        self._clock     = clock
        self._drop_after = drop_after
        self._away      = away
        self._status    = status

    def get(self, url):
        self.urls.append(url)
        limit   = int(parse_qs(urlsplit(url).query)["limit"][0])
        now     = self._clock()
        opened  = [bar for bar in self._bars if bar.open_time <= now][::-1][:limit]

        return {
            "retCode":  self._status,
            "retMsg":   "OK",
            "time":     int(now.timestamp() * 1000),
            "result":   {"list": [row(bar) for bar in opened]},
        }

    def connect(self, url):
        self.connects += 1
        drop = self._drop_after if self.connects == 1 else None
        return FakeSocket(self, drop)

    def next_close(self):
        """The next bar to close after now, or None when the bars have run out."""
        now = self._clock()
        return next((bar for bar in self._bars if bar.open_time + timedelta(minutes=1) > now), None)


class FakeSocket:
    def __init__(self, bybit, drop_after):
        self._bybit         = bybit
        self._drop_after    = drop_after
        self._sent_closes   = 0

    def send(self, text):
        self._bybit.sent.append(json.loads(text))

    def recv(self, timeout):
        clock = self._bybit._clock

        if self._drop_after is not None and self._sent_closes == self._drop_after:
            clock.move_to(clock() + self._bybit._away)
            raise ConnectionError("connection closed")

        bar = self._bybit.next_close()

        if bar is None:
            raise DataEnded()

        clock.move_to(bar.open_time + timedelta(minutes=1, seconds=1))
        self._sent_closes += 1

        return json.dumps(
            {
                "topic":    "kline.1.BTCUSDT",
                "type":     "snapshot",
                "ts":       int(clock().timestamp() * 1000),
                "data":     [dict(zip(KEYS, row(bar), strict=False)) | {"confirm": True}],
            }
        )

    def close(self):
        pass


KEYS = ["start", "open", "high", "low", "close", "volume"]


def row(bar):
    start = int(bar.open_time.timestamp() * 1000)
    return [str(start), str(bar.open), str(bar.high), str(bar.low), str(bar.close), str(bar.volume), "0"]
