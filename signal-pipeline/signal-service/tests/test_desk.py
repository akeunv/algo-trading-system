import json
from datetime import UTC, datetime
from pathlib import Path
from urllib.error import HTTPError, URLError

import pytest

from signal_service.core.signals import Direction, Signal
from signal_service.senders.desk import DeskSender, order_request

CONTRACT    = Path(__file__).resolve().parents[2] / "contract" / "signals.json"
URL         = "http://127.0.0.1:5000/order"
SIGNAL      = Signal("MALC", Direction.BUY, 2000.5, datetime(2026, 1, 5, 10, 40, tzinfo=UTC))


class RecordingPost:
    def __init__(self, error=None):
        self.requests   = []
        self._error     = error

    def __call__(self, request, timeout):
        self.requests.append((request, timeout))

        if self._error:
            raise self._error


def test_posts_the_signal_as_json_to_the_desk(caplog):
    post = RecordingPost()

    DeskSender(URL, timeout=3, post=post).send(SIGNAL)

    request, timeout = post.requests[0]
    assert (request.full_url, request.get_method(), timeout) == (URL, "POST", 3)
    assert request.get_header("Content-type") == "application/json"
    assert json.loads(request.data) == {"Strategy": "MALC", "Direction": "BUY", "Price": 2000.5}
    assert "Sent MALC BUY at 2000.5 for the 10:40 UTC bar" in caplog.text


@pytest.mark.parametrize(
    ("error", "message"),
    [
        (URLError("refused"),                               "Desk not reachable, MALC BUY at 2000.5 not sent"),
        (TimeoutError(),                                    "Desk not reachable, MALC BUY at 2000.5 not sent"),
        (HTTPError(URL, 400, "Bad Request", None, None),    "Desk answered 400, MALC BUY at 2000.5 not taken"),
    ],
    ids=["refused", "timed out", "rejected"],
)
def test_a_signal_that_does_not_reach_the_desk_is_logged_not_raised(caplog, error, message):
    DeskSender(URL, post=RecordingPost(error)).send(SIGNAL)

    assert message in caplog.text


def signals_in_the_contract():
    """The contract's requests that the signal service can send: a known direction with a price."""
    for example in json.loads(CONTRACT.read_text(encoding="utf-8")):
        request = example["request"]

        if request and "Price" in request and request["Direction"] in set(Direction):
            yield pytest.param(request, id=example["name"])


@pytest.mark.parametrize("body", list(signals_in_the_contract()))
def test_the_body_matches_the_shared_contract(body):
    signal = Signal(body["Strategy"], Direction(body["Direction"]), body["Price"], SIGNAL.bar_time)

    assert order_request(signal) == body
