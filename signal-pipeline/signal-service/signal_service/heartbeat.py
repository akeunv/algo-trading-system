"""A file whose modified time shows that every runner of the service is still going.

Each runner counts as alive while it waits on purpose or works on a bar. Its waits are cut into
slices of at most ten seconds, and each slice starts with a beat. A call without a time limit that
never returns, such as a request to the MT5 terminal, stops the beats of that runner. The main
thread writes the time of the oldest beat as the modified time of the file, and the supervisor
script restarts the service when that time grows too old.

The file shows only that the runners move. It does not show that bars arrive.
"""

import logging
import os
import threading
import time
from collections.abc import Callable
from pathlib import Path

log = logging.getLogger(__name__)

SLICE = 10.0

Sleep = Callable[[float], None]


class Heartbeat:
    """The newest beat of each runner, and the file that holds the oldest of them."""

    def __init__(
        self,
        path: Path,
        clock: Callable[[], float] = time.time,
        monotonic: Callable[[], float] = time.monotonic,
        sleep: Sleep = time.sleep,
    ):
        self._path = path
        self._clock = clock
        self._monotonic = monotonic
        self._sleep = sleep
        self._beats: dict[str, float] = {}
        self._lock = threading.Lock()
        self._failing = False

    def register(self, key: str) -> None:
        """Adds a runner, with the time of now as its first beat."""
        self.beat(key)

    def beat(self, key: str) -> None:
        with self._lock:
            self._beats[key] = self._clock()

    def beat_all(self) -> None:
        with self._lock:
            now = self._clock()
            self._beats = dict.fromkeys(self._beats, now)

    def write(self) -> None:
        """Sets the modified time of the file to the oldest beat, making the file when it is missing.

        A failure is logged once, and again only after a write has worked in between.
        """
        with self._lock:
            if not self._beats:
                return

            oldest = min(self._beats.values())

        try:
            if not self._path.exists():
                self._path.touch()

            os.utime(self._path, (oldest, oldest))
        except OSError as error:
            if not self._failing:
                log.warning("Could not write the heartbeat file %s: %s", self._path, error)

            self._failing = True
            return

        self._failing = False

    def sleeper(self, key: str) -> Sleep:
        """A sleep for one runner, which beats for it before each slice."""
        return self._sleeper(lambda: self.beat(key))

    def sleeper_all(self) -> Sleep:
        """A sleep that beats for every runner, for waits that hold up all of them, such as
        connecting to the terminal again while the other runners wait for the shared connection.
        """
        return self._sleeper(self.beat_all)

    def _sleeper(self, beat: Callable[[], None]) -> Sleep:
        def sleep(seconds: float) -> None:
            end = self._monotonic() + seconds

            while (left := end - self._monotonic()) > 0:
                beat()
                self._sleep(min(SLICE, left))

        return sleep
