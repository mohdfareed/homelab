#!/usr/bin/env python3
"""Deploy the host API after the native Tailscale client is connected."""

import json
import shlex
import shutil
import subprocess
import time
from pathlib import Path
from string import Template

_DIRECTORY = Path(__file__).resolve().parents[1] / "api"
_SUPERVISOR = Path("/opt/homebrew/etc/supervisor.d")
_SERVE = ["/Applications/Tailscale.app/Contents/MacOS/Tailscale", "serve"]


def main() -> None:
    """Update the owned Supervisor job and private Serve path only."""
    settings = json.loads((_DIRECTORY / "settings.json").read_text())
    waitress = shutil.which("waitress-serve")
    supervisorctl = shutil.which("supervisorctl")
    if not waitress or not supervisorctl or not Path("/opt/homebrew/bin/wakeonlan").is_file():
        raise FileNotFoundError("Install Waitress, Supervisor and wakeonlan before the host API")

    config = Template((_DIRECTORY / "supervisor.ini").read_text()).substitute(
        directory=_DIRECTORY, waitress=shlex.quote(waitress), port=settings["port"]
    )
    origin = f"http://127.0.0.1:{settings['port']}"
    status = subprocess.check_output([*_SERVE, "status", "--json"], text=True)
    web = (json.loads(status) or {}).get("Web") or {}
    handlers = web.get(settings["host"] + ":443", {}).get("Handlers", {})
    if "/api" in handlers and handlers["/api"].get("Proxy") != origin + "/api":
        raise RuntimeError("Unexpected Tailscale Serve destination for /api")

    control = [supervisorctl, "-c", "/opt/homebrew/etc/supervisord.conf"]
    _start_supervisor(control)
    _install_job(control, config)
    subprocess.run([*_SERVE, "--bg", "--set-path=/api", origin + "/api"], check=True)


def _start_supervisor(control: list[str]) -> None:
    """Wait for Homebrew's asynchronous service startup."""
    subprocess.run(["brew", "services", "start", "supervisor"], check=True)
    for _ in range(20):
        ready = subprocess.run([*control, "pid"], capture_output=True, timeout=5, check=False)
        if ready.returncode == 0:
            return
        time.sleep(0.25)
    raise RuntimeError("Supervisor control socket unavailable")


def _install_job(control: list[str], config: str) -> None:
    """Install the host API configuration and reload its Supervisor job."""
    _SUPERVISOR.mkdir(parents=True, exist_ok=True)
    (_SUPERVISOR / "homelab-api.ini").write_text(config)
    subprocess.run([*control, "update", "homelab-api"], check=True)
    # Supervisor does not reload changed Python modules when the INI is unchanged.
    subprocess.run([*control, "restart", "homelab-api"], check=True)
    subprocess.run([*control, "status", "homelab-api"], check=True)


if __name__ == "__main__":
    main()
