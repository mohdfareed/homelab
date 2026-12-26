"""Provision the Windows host, private SSH link and homelab command."""

from app.config.models import FileMapping, Module, Platform

from config.modules import shell

module = Module(
    platforms=[Platform.WIN],
    depends=[shell],
    files=[
        FileMapping(
            source="ssh/homelab-server-local",
            target="~/.ssh/config.d/homelab-server-local",
            mode=0o600,
        ),
        FileMapping(
            source="homelab.ps1",
            target="~/.local/bin/homelab.ps1",
            platforms=[Platform.WIN],
        ),
    ],
)
