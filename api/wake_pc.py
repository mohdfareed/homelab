"""Send Wake-on-LAN packets from the M1 to the PC."""

import json
import math
import subprocess
import time
from pathlib import Path
from threading import Lock

from flask import current_app, request

_settings = json.loads(Path(__file__).with_name("wake_pc.json").read_text())
_lock = Lock()
_next_attempt = 0.0


def wake_pc():
    """Require an explicit empty request and serialize wake attempts."""
    global _next_attempt
    if request.headers.get("X-Wake-PC") != "1":
        return {"message": "Wake action header required"}, 403
    if request.content_length not in (None, 0) or "Transfer-Encoding" in request.headers:
        return {"message": "Empty body required"}, 400

    # Keep battery requests independent while concurrent wake requests share a cooldown.
    if not _lock.acquire(blocking=False):
        return {"message": "Wake in progress"}, 429, {"Retry-After": "1"}
    try:
        remaining = _next_attempt - time.monotonic()
        if remaining > 0:
            return (
                {"message": "Wait before retrying"},
                429,
                {"Retry-After": str(math.ceil(remaining))},
            )

        addresses = [interface["mac"] for interface in _settings["interfaces"].values()]
        try:
            subprocess.run(
                ["/opt/homebrew/bin/wakeonlan", *addresses],
                check=True,
                capture_output=True,
                timeout=_settings["timeout_seconds"],
            )
            message, status = "Wake sent", 200
        except (OSError, subprocess.SubprocessError) as error:
            current_app.logger.error("Wake command failed (%s)", type(error).__name__)
            message, status = "Wake command failed; check helper log", 502

        cooldown = _settings["cooldown_seconds"]
        _next_attempt = time.monotonic() + cooldown
        return {"message": message}, status, {"Retry-After": str(math.ceil(cooldown))}
    finally:
        _lock.release()
