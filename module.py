"""Install the homelab command and the SSH route to the server."""

from app.config.models import FileMapping, Module, Platform

from config.modules import shell

_ssh_target = "~/.ssh/config.d/homelab-server-local"

module = Module(
    platforms=[Platform.MAC, Platform.WIN],
    depends=[shell],
    files=[
        FileMapping(source="ssh/homelab-server-local", target=_ssh_target, mode=0o600),
        FileMapping(source="homelab.ps1", target="~/.local/bin/homelab.ps1"),
    ],
    overrides=[
        # The VM host supplies a direct route in its machine directory.
        FileMapping(source="ssh/homelab-server-local", target=_ssh_target, mode=0o600),
    ],
)
