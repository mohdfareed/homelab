#!/usr/bin/env python3
"""Take an on-demand, offline Restic snapshot of the server's app state."""

import json
import signal
import subprocess
import sys
from pathlib import Path

from storage import app_state, check_storage

# =============================================================================
# MARK: Back up application state
# =============================================================================


def main() -> None:
    """Back up app state with Restic, restart stopped writers and check the repository."""
    if sys.platform == "win32":
        raise RuntimeError("This script runs on the Linux server. Use 'homelab backup' instead.")

    # Reject redirected or empty paths before interrupting services.
    root = check_storage().parent
    repo = root / "Backups/Homelab"
    state = app_state()
    if repo.resolve() != repo or not (repo / "config").is_file():
        raise RuntimeError("Expected an initialized Restic repository on the storage HDD")
    if state.resolve() != state or not state.is_dir() or not any(state.iterdir()):
        raise RuntimeError("Missing or empty app state")

    # Check repository access and display free space before interrupting writers.
    restic = ["sudo", "-n", "restic", "-r", str(repo), "--password-file", "/root/restic-password"]
    subprocess.run(["sudo", "-v"], check=True)
    subprocess.run([*restic, "snapshots", "--latest", "1"], check=True)
    subprocess.run(["df", "-h", str(repo)], check=True)

    # Restart the same containers by ID even if their names change.
    writers = _writers(state)
    if writers:
        print("Stopping during backup:", ", ".join(writers), flush=True)

    # A disconnected SSH terminal must not skip the restart attempt.
    signal.signal(signal.SIGHUP, signal.SIG_IGN)
    stopped = []
    try:
        for container in writers.values():
            # Docker can stop a container even if the client loses the response.
            stopped.append(container)
            subprocess.run(["docker", "stop", "--time", "60", container], check=True)

        # A new writer may have started while the others stopped.
        if _writers(state):
            raise RuntimeError("App state is still in use")

        # Keep Plex databases and metadata, skipping disposable cache and logs.
        plex = state / "plex/Library/Application Support/Plex Media Server"
        exclude = [f"--exclude={plex}/Cache", f"--exclude={plex}/Logs"]
        subprocess.run(
            [*restic, "backup", "--one-file-system", *exclude, str(state)],
            stdout=subprocess.DEVNULL,
            check=True,
        )
    finally:
        if stopped:
            subprocess.run(["docker", "start", *stopped], check=True)

    # Long snapshots can outlast the sudo timestamp. Prompt only after restart.
    subprocess.run(["sudo", "-v"], check=True)
    subprocess.run([*restic, "check"], check=True)


# =============================================================================
# MARK: Find running containers
# =============================================================================


def _writers(state: Path) -> dict[str, str]:
    """Map names to container IDs for writable binds overlapping the backup source."""
    ids = subprocess.check_output(["docker", "ps", "-q"], text=True).split()
    if not ids:
        return {}

    # A bind of a parent directory also grants access to the state beneath it.
    containers = json.loads(subprocess.check_output(["docker", "inspect", *ids]))
    writers = {}
    for container in containers:
        for mount in container["Mounts"]:
            if mount["Type"] != "bind" or not mount["RW"]:
                continue
            source = Path(mount["Source"]).resolve()
            if source.is_relative_to(state) or state.is_relative_to(source):
                # A normal restart would lose the operator's paused state.
                if container["State"]["Paused"]:
                    raise RuntimeError(f"Paused writer: {container['Name']}")
                writers[container["Name"].lstrip("/")] = container["Id"]
    return writers


if __name__ == "__main__":
    main()
