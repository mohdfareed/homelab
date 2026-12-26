"""Check every project's 1Password access before changing the running stack."""

import getpass
import os
import subprocess
import sys
import warnings
from pathlib import Path

_TOKEN = Path.home() / ".config/machine/credentials/1password-token"


def authenticate(projects: dict[Path, list[str]]) -> dict[str, str]:
    """Verify project access, save a validated token and return the CLI environment."""

    # Connect credentials would take precedence over the server's service account.
    env = os.environ.copy()
    env.pop("OP_CONNECT_HOST", None)
    env.pop("OP_CONNECT_TOKEN", None)

    saved = ""
    if _TOKEN.is_file():
        _TOKEN.chmod(0o600)
        saved = _TOKEN.read_text().strip()

    # Retry the entire project list because a replacement can have different grants.
    token = saved or _prompt()
    env["OP_SERVICE_ACCOUNT_TOKEN"] = token
    while not _has_access(projects, env):
        if not sys.stdin.isatty() or input("Replace token? [y/N] ").strip().lower() != "y":
            raise RuntimeError("Deployment stopped. Saved token unchanged.")
        token = _prompt()
        env["OP_SERVICE_ACCOUNT_TOKEN"] = token

    # Leave the saved token untouched on cancellation or failed validation.
    if token != saved:
        _TOKEN.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
        _TOKEN.touch(mode=0o600)
        _TOKEN.write_text(token)
    return env


def _has_access(projects: dict[Path, list[str]], env: dict[str, str]) -> bool:
    """Check whether 1Password can resolve every project's secret references."""
    # Probe with a no-op so Docker failures cannot trigger a token prompt.
    for project, command in projects.items():
        probe = [*command, "--", "/usr/bin/true"]
        if subprocess.run(probe, cwd=project, env=env, check=False).returncode:
            print(f"Could not load 1Password secrets for {project.name}.", flush=True)
            return False
    return True


def _prompt() -> str:
    if not sys.stdin.isatty():
        raise RuntimeError("Run homelab deploy in a terminal to enter the service-account token.")

    # Abort if getpass would fall back to echoing the token.
    with warnings.catch_warnings():
        warnings.simplefilter("error", getpass.GetPassWarning)
        token = getpass.getpass("1Password service-account token (hidden): ").strip()
    if not token:
        raise ValueError("No token entered. Saved token unchanged.")
    return token
