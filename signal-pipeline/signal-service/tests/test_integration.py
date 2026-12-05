"""The whole service on the synthetic sample: replay feed, runner, freshness check and sender.

The expected signals come from asking the strategy directly about every run of bars in the sample.
The service must send exactly those, with nothing lost, repeated or late.
"""

import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from fakes import RecordingSender
from signal_service.__main__ import build, run_all
from signal_service.core.freshness import FreshSignals
from signal_service.core.runner import Runner
from signal_service.feeds.replay import ReplayFeed
from signal_service.settings import DeskSettings, FeedSettings, ReplaySettings, Settings
from signal_service.strategy_table import load_strategies
from synthetic import SAMPLE, sample_bars

MALC    = load_strategies()["MALC"]
BARS    = sample_bars()
WARMUP  = MALC.strategy.bars_needed


def expected_signals():
    """(bar, direction) for every bar after the warm-up on which the strategy decides."""
    n = MALC.strategy.bars_needed

    for end in range(WARMUP, len(BARS)):
        if direction := MALC.strategy.decide(BARS[end - n + 1 : end + 1]):
            yield BARS[end], direction


def test_the_runner_sends_what_the_strategy_decides():
    feed    = ReplayFeed(BARS, MALC.interval, WARMUP)
    sender  = RecordingSender()

    Runner(feed, [MALC.strategy], FreshSignals(sender, MALC.interval, feed.clock)).run()

    sent = [(signal.bar_time, signal.direction, signal.price) for signal in sender.sent]
    assert sent == [(bar.open_time, direction, bar.close) for bar, direction in expected_signals()]
    assert len(sent) == 8


@pytest.fixture
def desk():
    """A stand-in for the trading desk on a free local port, keeping every body it receives."""
    bodies = []

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            bodies.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
            self.send_response(200)
            self.end_headers()

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    yield f"http://127.0.0.1:{server.server_port}/order", bodies

    server.shutdown()
    server.server_close()


def test_the_service_posts_the_signals_to_the_desk(desk):
    url, bodies = desk
    settings    = Settings(FeedSettings("replay"), ReplaySettings(SAMPLE, speed=0), desk=DeskSettings(url))

    run_all(build(settings, {"MALC": MALC}))

    assert bodies == [
        {"Strategy": "MALC", "Direction": str(direction), "Price": bar.close} for bar, direction in expected_signals()
    ]
