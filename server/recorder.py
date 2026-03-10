"""Mic recording via sounddevice subprocess.

Uses subprocess.Popen (not os.fork) to spawn the recording child process,
avoiding deadlocks with Python 3.13's multi-threaded runtime.
"""

from __future__ import annotations

import contextlib
import json
import os
import signal
import subprocess
import sys
import tempfile
import time
from datetime import UTC, datetime
from pathlib import Path
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    import numpy as np

_SAMPLE_RATE = 16000
_CHANNELS = 1
_STATE_DIR = Path(tempfile.gettempdir()) / "scribe-server"
_PID_FILE = _STATE_DIR / "recorder.pid"
_META_FILE = _STATE_DIR / "recorder.json"
_RECORDINGS_DIR = _STATE_DIR / "recordings"


def _ensure_dirs() -> None:
    _STATE_DIR.mkdir(parents=True, exist_ok=True)
    _RECORDINGS_DIR.mkdir(parents=True, exist_ok=True)


def _recording_path(title: str) -> Path:
    _ensure_dirs()
    ts = datetime.now(tz=UTC).strftime("%Y-%m-%d_%H-%M-%S")
    slug = title.replace(" ", "_").lower()[:50]
    return _RECORDINGS_DIR / f"{ts}_{slug}.wav"


def _record_worker(wav_path_str: str, title: str) -> None:
    """Entry point for the spawned recording child process."""
    import numpy as np  # noqa: PLC0415
    import sounddevice as sd  # noqa: PLC0415
    import soundfile as sf  # noqa: PLC0415

    wav_path = Path(wav_path_str)

    _PID_FILE.write_text(str(os.getpid()))
    meta = {
        "pid": os.getpid(),
        "wav_path": wav_path_str,
        "title": title,
        "started_at": datetime.now(tz=UTC).astimezone().isoformat(),
    }
    _META_FILE.write_text(json.dumps(meta))

    frames: list[np.ndarray] = []
    stop_flag = False

    def on_signal(signum: int, frame: object) -> None:  # noqa: ARG001
        nonlocal stop_flag
        stop_flag = True

    signal.signal(signal.SIGUSR1, on_signal)

    try:
        with sd.InputStream(
            samplerate=_SAMPLE_RATE,
            channels=_CHANNELS,
            dtype="float32",
            blocksize=_SAMPLE_RATE,
        ) as stream:
            while not stop_flag:
                data, _overflowed = stream.read(_SAMPLE_RATE)
                frames.append(data.copy())

        audio = np.concatenate(frames, axis=0)
        sf.write(str(wav_path), audio, _SAMPLE_RATE, subtype="PCM_16")
    except sd.PortAudioError as exc:
        _write_error(str(exc))
    except OSError as exc:
        _write_error(str(exc))
    finally:
        _PID_FILE.unlink(missing_ok=True)


def _write_error(msg: str) -> None:
    """Write error to log file (child process has no stdout)."""
    err_file = _STATE_DIR / "recorder-errors.log"
    with contextlib.suppress(OSError), err_file.open("a") as f:
        f.write(f"[{datetime.now(tz=UTC).strftime('%Y-%m-%d %H:%M:%S')}] {msg}\n")


def start_recording(title: str = "Untitled Recording") -> None:
    """Spawn a detached child process that records audio until signaled."""
    _ensure_dirs()

    if _PID_FILE.exists():
        pid = int(_PID_FILE.read_text().strip())
        try:
            os.kill(pid, 0)
            msg = f"Recording already in progress (pid {pid}). Stop it first."
            raise RuntimeError(msg)
        except ProcessLookupError:
            _PID_FILE.unlink()

    wav_path = _recording_path(title)

    subprocess.Popen(  # noqa: S603
        [
            sys.executable,
            "-c",
            "from server.recorder import _record_worker; "
            f"_record_worker({str(wav_path)!r}, {title!r})",
        ],
        start_new_session=True,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )

    time.sleep(0.5)
    if _PID_FILE.exists():
        return
    msg = "Failed to start recording process."
    raise RuntimeError(msg)


def stop_recording() -> dict:
    """Signal the recording process to stop. Returns recording metadata."""
    if not _PID_FILE.exists():
        msg = "No active recording found."
        raise RuntimeError(msg)

    pid = int(_PID_FILE.read_text().strip())

    if not _META_FILE.exists():
        msg = "Recording metadata missing."
        raise RuntimeError(msg)

    meta = json.loads(_META_FILE.read_text())

    try:
        os.kill(pid, signal.SIGUSR1)
    except ProcessLookupError:
        _PID_FILE.unlink(missing_ok=True)
        _META_FILE.unlink(missing_ok=True)
        msg = "Recording process is no longer running."
        raise RuntimeError(msg)  # noqa: B904

    for _ in range(30):
        time.sleep(0.5)
        if not _PID_FILE.exists():
            break
    else:
        with contextlib.suppress(ProcessLookupError):
            os.kill(pid, signal.SIGKILL)
        _PID_FILE.unlink(missing_ok=True)

    stopped_at = datetime.now(tz=UTC).astimezone()
    started = datetime.fromisoformat(meta["started_at"])
    duration_sec = (stopped_at - started).total_seconds()
    meta["stopped_at"] = stopped_at.isoformat()
    meta["duration_sec"] = duration_sec

    _META_FILE.unlink(missing_ok=True)
    return meta


def get_status() -> dict | None:
    """Return active recording info or None."""
    if not _META_FILE.exists():
        return None

    meta = json.loads(_META_FILE.read_text())
    pid = meta.get("pid")

    try:
        os.kill(pid, 0)
    except (ProcessLookupError, TypeError):
        _META_FILE.unlink(missing_ok=True)
        _PID_FILE.unlink(missing_ok=True)
        return None

    started = datetime.fromisoformat(meta["started_at"])
    meta["elapsed_sec"] = (datetime.now(tz=UTC).astimezone() - started).total_seconds()
    return meta
