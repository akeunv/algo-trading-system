import os
import threading

import pytest

import signal_service.__main__ as main
from signal_service.heartbeat import SLICE, Heartbeat


class FakeTime:
    """A wall clock and a monotonic clock that move only when the fake sleep is called."""

    def __init__(self, now=1_000_000.0):
        self.now    = now
        self.slept  = []

    def clock(self):
        return self.now

    def monotonic(self):
        return self.now

    def sleep(self, seconds):
        self.slept.append(seconds)
        self.now += seconds


def heartbeat_of(path, time=None):
    time = time or FakeTime()
    return Heartbeat(path, clock=time.clock, monotonic=time.monotonic, sleep=time.sleep), time


def modified(path):
    return os.stat(path).st_mtime


def test_the_file_holds_the_oldest_beat(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")
    time.now += 30
    heartbeat.register("1h")
    time.now += 30
    heartbeat.beat("1m")

    heartbeat.write()

    assert modified(tmp_path / "service.heartbeat") == pytest.approx(1_000_030.0, abs=1e-3)


def test_a_runner_that_never_beat_counts_from_its_registration(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")
    time.now += 500
    heartbeat.register("1h")

    heartbeat.write()

    assert modified(tmp_path / "service.heartbeat") == pytest.approx(1_000_000.0, abs=1e-3)


def test_beat_all_moves_every_runner(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")
    heartbeat.register("1h")
    time.now += 100

    heartbeat.beat_all()
    heartbeat.write()

    assert modified(tmp_path / "service.heartbeat") == pytest.approx(1_000_100.0, abs=1e-3)


def test_nothing_is_written_without_runners(tmp_path):
    heartbeat, _ = heartbeat_of(tmp_path / "service.heartbeat")

    heartbeat.write()

    assert not (tmp_path / "service.heartbeat").exists()


def test_a_clock_that_goes_back_gives_the_older_time(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")
    heartbeat.register("1h")
    time.now -= 60
    heartbeat.beat("1h")

    heartbeat.write()

    assert modified(tmp_path / "service.heartbeat") == pytest.approx(999_940.0, abs=1e-3)


def test_a_failed_write_warns_once_until_a_write_works(tmp_path, caplog):
    folder = tmp_path / "logs"
    heartbeat, _ = heartbeat_of(folder / "service.heartbeat")
    heartbeat.register("1m")

    heartbeat.write()
    heartbeat.write()
    folder.mkdir()
    heartbeat.write()
    folder_file = folder / "service.heartbeat"
    folder_file.unlink()
    folder.rmdir()
    heartbeat.write()

    warnings = [record for record in caplog.records if "Could not write the heartbeat file" in record.message]

    assert len(warnings) == 2


def test_a_sleep_is_cut_into_slices_that_each_start_with_a_beat(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")
    heartbeat.register("1h")
    beats = []
    heartbeat.beat = lambda key: beats.append((key, time.now))

    heartbeat.sleeper("1m")(25)

    assert time.slept == [SLICE, SLICE, 5]
    assert beats == [("1m", 1_000_000.0), ("1m", 1_000_010.0), ("1m", 1_000_020.0)]


def test_a_sleep_of_zero_or_less_does_not_sleep(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")

    heartbeat.sleeper("1m")(0)
    heartbeat.sleeper("1m")(-3)

    assert time.slept == []


def test_a_shared_sleep_beats_for_every_runner(tmp_path):
    heartbeat, time = heartbeat_of(tmp_path / "service.heartbeat")
    heartbeat.register("1m")
    heartbeat.register("1h")

    heartbeat.sleeper_all()(15)
    heartbeat.write()

    assert time.slept == [SLICE, 5]
    assert modified(tmp_path / "service.heartbeat") == pytest.approx(1_000_010.0, abs=1e-3)


class BeatingRunner:
    """Keeps beating through its sleeper until told to stop."""

    def __init__(self, sleep):
        self.stop   = threading.Event()
        self._sleep = sleep

    def run(self):
        while not self.stop.is_set():
            self._sleep(0.01)


class StuckRunner:
    """Stands for a call that never returns, until the test lets it go."""

    def __init__(self):
        self.stop = threading.Event()

    def run(self):
        self.stop.wait(5)


def test_the_file_stops_moving_when_one_runner_is_stuck(tmp_path, monkeypatch):
    monkeypatch.setattr(main, "HEARTBEAT_SECONDS", 0.01)
    path        = tmp_path / "service.heartbeat"
    heartbeat   = Heartbeat(path)
    heartbeat.register("1m")
    heartbeat.register("1h")
    registered  = heartbeat._beats["1h"]
    beating     = BeatingRunner(heartbeat.sleeper("1m"))
    stuck       = StuckRunner()

    def stop_later():
        threading.Event().wait(0.3)
        beating.stop.set()
        stuck.stop.set()

    threading.Thread(target=stop_later, daemon=True).start()
    main.run_all([beating, stuck], heartbeat)

    assert modified(path) == pytest.approx(registered, abs=1e-3)


def test_the_heartbeat_comes_from_the_option_or_the_environment(tmp_path):
    option, variable = tmp_path / "option.heartbeat", tmp_path / "variable.heartbeat"

    chosen          = main.parse_arguments(["--heartbeat", str(option)], environ={"SIGNAL_HEARTBEAT": str(variable)})
    from_variable   = main.parse_arguments([], environ={"SIGNAL_HEARTBEAT": str(variable)})
    empty           = main.parse_arguments([], environ={"SIGNAL_HEARTBEAT": ""})
    none            = main.parse_arguments([], environ={})

    assert (chosen.heartbeat, from_variable.heartbeat) == (option, variable)
    assert (empty.heartbeat, none.heartbeat) == (None, None)


def test_an_empty_option_means_no_heartbeat_even_with_the_variable(tmp_path):
    arguments = main.parse_arguments(["--heartbeat", ""], environ={"SIGNAL_HEARTBEAT": str(tmp_path / "x.heartbeat")})

    assert arguments.heartbeat is None
