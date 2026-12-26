#!/usr/bin/env python3
"""Resolve server storage for the homelab."""

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

# =============================================================================
# MARK: Storage paths
# =============================================================================


def app_state() -> Path:
    """Keep service state and its backup source on the server system disk."""
    return Path.home() / ".homelab"


def check_storage(*, prepare: bool = False) -> Path:
    """Only deployment may create the media layout on the verified disk."""
    media = _mount() / "Media"
    folders = (
        "movies",
        "series",
        "anime",
        "downloads",
    )
    for name in folders:
        path = media / name
        if path.resolve() != path:
            raise RuntimeError(f"Redirected media directory: {path}")
        if prepare:
            path.mkdir(exist_ok=True)
        if not path.is_dir() or not os.access(path, os.W_OK | os.X_OK):
            raise RuntimeError(f"Missing or unwritable media directory: {path}")

    return media


def _mount() -> Path:
    """Require the configured HDD before creating or using directories."""

    # An empty mount point on the system disk must never pass as the storage HDD.
    mount = Path("/srv/storage")
    if mount.resolve() != mount:
        raise RuntimeError(f"Redirected mount point: {mount}")

    # Compare the declared UUID with the live mount before trusting its contents.
    expected = subprocess.check_output(
        ["findmnt", "--fstab", "--mountpoint", str(mount), "-nro", "SOURCE"], text=True
    ).strip()
    actual = subprocess.check_output(
        [
            "findmnt",
            "--mountpoint",
            str(mount),
            "--types",
            "ext4,xfs",
            "-nro",
            "UUID",
        ],
        text=True,
    ).strip()
    if not re.fullmatch(r"[a-fA-F0-9-]+", actual) or expected != f"UUID={actual}":
        raise RuntimeError(f"Wrong storage filesystem at {mount}")

    return mount


# =============================================================================
# MARK: Disk usage
# =============================================================================


def _usage(root: Path) -> None:
    """Scan the shared folders only when the host requests a breakdown."""
    folders = {
        root / "Media": "Media",
        root / "Drive": "Drive",
        root / "Backups/TimeMachine": "Time Machine",
        root / "Backups/Homelab": "Homelab backups",
    }

    # One pass counts files hard-linked between folders only once.
    output = subprocess.check_output(["sudo", "du", "-sx", "-B1", "--", *folders], text=True)
    accounted = 0
    for line in output.splitlines():
        size, path = line.split("\t", 1)
        accounted += int(size)
        print(f"{folders[Path(path)]:18} {int(size) / 1e9:8.1f} GB")

    # Filesystem usage includes data outside the four folders and filesystem overhead.
    total, used, free = shutil.disk_usage(root)
    print(f"Other              {max(0, used - accounted) / 1e9:8.1f} GB")
    print(f"HDD: {used / 1e9:.1f} GB used of {total / 1e9:.1f} GB, {free / 1e9:.1f} GB available")


if __name__ == "__main__":
    root = _mount()
    if sys.argv[1:] == ["--usage"]:
        _usage(root)
