"""Compose variables derived from the Linux server and its application state."""

import getpass
import os
import subprocess
import sys
import warnings
from pathlib import Path

from storage import app_state


def compose_settings(media: Path) -> dict[str, str]:
    """Return Compose paths, the server timezone and the deploying user's UID and GID."""
    if sys.platform == "win32":
        raise RuntimeError("This script runs on the Linux server. Use 'homelab deploy' instead.")

    timezone = subprocess.check_output(
        ["timedatectl", "show", "--property=Timezone", "--value"], text=True
    ).strip()
    return {
        "MC_HOMELAB_MEDIA_DIR": str(media),
        "MC_HOMELAB_STORAGE_DIR": str(app_state()),
        "MC_HOMELAB_TIMEZONE": timezone,
        "PUID": str(os.getuid()),
        "PGID": str(os.getgid()),
    }


def first_run_settings(project: Path) -> dict[str, str]:
    """Collect an optional Plex claim token for an interactive media deployment."""
    if project.name != "media" or not sys.stdin.isatty():
        return {}

    preferences = app_state() / "plex/Library/Application Support/Plex Media Server/Preferences.xml"
    if preferences.is_file():
        # Match Plex's first-run test without loading its token into the launcher.
        probe = ["grep", "-qE", 'PlexOnlineToken="[^"]+"', preferences]
        result = subprocess.run(probe, check=False)
        if result.returncode == 0:
            return {}
        # Only a clean no-match means the server may need a claim.
        if result.returncode != 1:
            raise RuntimeError("Cannot check Plex claim status")

    # Enter skips the claim. Never fall back to a visible token prompt.
    with warnings.catch_warnings():
        warnings.simplefilter("error", getpass.GetPassWarning)
        claim = getpass.getpass("Plex: paste token from https://plex.tv/claim or Enter to skip: ")
    return {"PLEX_CLAIM": claim.strip()}
