import json
from datetime import timedelta
from itertools import islice
from urllib.error import HTTPError

import pytest

import signal_service.feeds.bybit as bybit_module
from fake_bybit import KEYS, DataEnded, FakeBybit, FakeTime, row
from signal_service.core.bars import Interval
from signal_service.feeds.bybit import USER_AGENT, BybitFeed, _Socket
from synthetic import sine_bars

BARS    = sine_bars(40)
WARMUP  = 10
START   = BARS[WARMUP - 1].open_time + timedelta(minutes=1, seconds=1)


def feed_of(lookback=None, interval=Interval.M1, **options):
    clock   = FakeTime(START, until=BARS[-1].open_time + timedelta(hours=1))
    bybit   = FakeBybit(BARS, clock, **options)
    feed    = BybitFeed(
        "BTCUSDT", interval, lookback=lookback or len(BARS) + 1,
        get=bybit.get, connect=bybit.connect, sleep=clock.sleep, monotonic=clock.monotonic,
    )

    return feed, clock, bybit


class ScriptedSocket:
    """Gives the messages in turn; None stands for a quiet spell that runs into the receive timeout."""

    def __init__(self, clock, messages):
        self.sent       = []
        self._clock     = clock
        self._messages  = list(messages)

    def send(self, text):
        self.sent.append(json.loads(text))

    def recv(self, timeout):
        if not self._messages:
            raise DataEnded()

        message = self._messages.pop(0)

        if message is None:
            self._clock.sleep(timeout)
            raise TimeoutError()

        return json.dumps(message)

    def close(self):
        pass


def closed_message(bar, confirm=True, topic="kline.1.BTCUSDT"):
    start = int(bar.open_time.timestamp() * 1000)
    data  = dict(zip(KEYS, row(bar), strict=False))

    return {"topic": topic, "ts": start + 61_000, "data": [data | {"confirm": confirm}]}


def test_asks_for_spot_bars_of_the_symbol_at_the_interval():
    feed, _, bybit = feed_of(interval=Interval.H4, lookback=5000)

    feed.history(5)

    assert bybit.urls == [
        "https://api.bybit.com/v5/market/kline?category=spot&symbol=BTCUSDT&interval=240&limit=1000"
    ]


def test_subscribes_to_the_kline_topic_of_the_symbol():
    feed, _, bybit = feed_of()

    next(feed.closed_bars())

    assert bybit.sent[0] == {"op": "subscribe", "args": ["kline.1.BTCUSDT"]}


def test_only_closed_bars_of_its_own_topic_come_out():
    feed, clock, bybit = feed_of()
    bar = BARS[WARMUP]
    bybit.connect = lambda url: ScriptedSocket(
        clock,
        [
            {"op": "subscribe", "success": True},
            closed_message(bar, confirm=False),
            closed_message(bar, topic="kline.1.ETHUSDT"),
            closed_message(bar),
        ],
    )
    feed._connect = bybit.connect

    assert next(feed.closed_bars()) == bar


def test_pings_every_twenty_seconds_while_quiet():
    feed, clock, bybit = feed_of()
    socket = ScriptedSocket(clock, [None, None, None])
    feed._connect = lambda url: socket

    with pytest.raises(DataEnded):
        next(feed.closed_bars())

    assert socket.sent[1:] == [{"op": "ping"}] * 3


def test_beats_before_each_wait_for_a_message():
    feed, clock, bybit = feed_of()
    beats = []
    feed._beat = lambda: beats.append(clock.monotonic())
    feed._connect = lambda url: ScriptedSocket(clock, [None, None, {"op": "pong"}])

    with pytest.raises(DataEnded):
        next(feed.closed_bars())

    assert len(beats) == 4
    assert beats[1] - beats[0] == beats[2] - beats[1] == 20


def test_a_403_answer_is_followed_by_ten_minutes_of_quiet(caplog):
    feed, clock, bybit = feed_of()
    answers = [HTTPError("url", 403, "Forbidden", None, None)]
    real_get = bybit.get
    feed._get = lambda url: (_ for _ in ()).throw(answers.pop()) if answers else real_get(url)

    feed.history(3)

    assert clock.now == START + timedelta(minutes=10)
    assert "Bybit refused the request (403); waiting 600 s" in caplog.text


def test_after_a_long_break_the_newest_bars_come_and_the_gap_is_logged(caplog):
    feed, _, _ = feed_of(lookback=4, drop_after=2, away=timedelta(minutes=10))
    feed.history(3)

    bars = list(islice(feed.closed_bars(), 5))

    assert bars[:2] == BARS[WARMUP : WARMUP + 2]
    assert bars[2] == BARS[WARMUP + 9]
    assert "Some BTCUSDT 1m bars before" in caplog.text
    assert "Lost Bybit (connection closed); connecting again in 1 s" in caplog.text


def test_the_clock_is_bybit_time_moved_on_by_the_time_since():
    feed, clock, _ = feed_of()
    feed.history(3)

    clock.sleep(5)

    assert feed.clock() == START + timedelta(seconds=5)


def test_the_requests_name_the_service(monkeypatch):
    seen = []

    class Answer:
        def __enter__(self):
            return self

        def __exit__(self, *args):
            pass

        def read(self):
            return b"{}"

    monkeypatch.setattr(bybit_module, "urlopen", lambda request, timeout: seen.append(request) or Answer())

    bybit_module._get("https://api.bybit.com/v5/market/kline")

    assert seen[0].get_header("User-agent") == USER_AGENT


def test_a_closed_websocket_comes_out_as_a_connection_error():
    class Closed(Exception):
        pass

    class Connection:
        def recv(self, timeout):
            raise Closed("going away")

    with pytest.raises(ConnectionError, match="going away"):
        _Socket(Connection(), Closed).recv(1)
