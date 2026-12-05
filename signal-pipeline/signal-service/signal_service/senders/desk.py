"""Sends signals to the trading desk, as the JSON of its POST /order endpoint.

The desk answers every signal it can read, and logs on its side whether it placed an order. A
signal that does not reach the desk is logged here and not sent again, because by the next try
its bar would be old.
"""

import json
import logging
from collections.abc import Callable
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.request import ProxyHandler, Request, build_opener

from signal_service.core.signals import Signal

log = logging.getLogger(__name__)

Post = Callable[[Request, float], None]


def order_request(signal: Signal) -> dict[str, Any]:
    """The JSON body that the desk expects for a signal."""
    return {"Strategy": signal.strategy, "Direction": str(signal.direction), "Price": signal.price}


class DeskSender:
    def __init__(self, url: str, timeout: float = 5.0, post: Post | None = None):
        self._url = url
        self._timeout = timeout
        self._post = post or _post

    def send(self, signal: Signal) -> None:
        body = json.dumps(order_request(signal)).encode()
        request = Request(self._url, data=body, headers={"Content-Type": "application/json"}, method="POST")
        what = f"{signal.strategy} {signal.direction} at {signal.price}"

        try:
            self._post(request, self._timeout)
        except HTTPError as error:
            log.warning("Desk answered %d, %s not taken", error.code, what)
        except (URLError, OSError):
            log.warning("Desk not reachable, %s not sent", what)
        else:
            log.info("Sent %s for the %s UTC bar", what, f"{signal.bar_time:%H:%M}")


def _post(request: Request, timeout: float) -> None:
    """Posts straight to the desk, without any proxy set up on the machine."""
    with build_opener(ProxyHandler({})).open(request, timeout=timeout) as response:
        response.read()
