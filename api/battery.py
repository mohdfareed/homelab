"""Read the M1 battery from macOS without changing its power settings."""

import re
import subprocess
import time
from threading import Lock

from flask import current_app

_lock = Lock()
_reading = None
_expires = 0.0


def battery():
    """Share a short-lived sample across dashboard tabs, including failed reads."""
    global _reading, _expires
    with _lock:
        if _reading is None or time.monotonic() >= _expires:
            _reading = _sample()
            _expires = time.monotonic() + 15
        return _reading


def _sample():
    unavailable = {"message": "Battery unavailable"}, 503
    try:
        result = subprocess.run(
            ["/usr/bin/pmset", "-g", "batt"],
            check=True,
            capture_output=True,
            text=True,
            timeout=3,
        )
    except (OSError, subprocess.SubprocessError) as error:
        current_app.logger.warning("Battery read failed (%s)", type(error).__name__)
        return unavailable

    match = re.search(r"(\d+)%;\s*([^;]+);", result.stdout)
    if not match or "present: false" in result.stdout or int(match[1]) > 100:
        return unavailable

    # pmset may report "(no estimate)" or "calculating" instead of a duration.
    estimate = re.match(r"\s*(\d+):([0-5]\d)\s+remaining\b", result.stdout[match.end() :])
    minutes = int(estimate[1]) * 60 + int(estimate[2]) if estimate else None
    state = match[2].strip()
    return {
        "percent": int(match[1]),
        "charging": state == "charging",
        "state": state,
        "remaining_minutes": minutes,
        "power_source": "AC" if "'AC Power'" in result.stdout else "battery",
        "sampled_at": time.time(),
    }
