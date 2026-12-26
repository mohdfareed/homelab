#!/usr/bin/env pwsh

<#
.SYNOPSIS
    Manage the Linux server over the private Hyper-V link.
.PARAMETER Action
    Use ssh for a shell, status for containers or storage for HDD usage.
    Setup provisions Ubuntu and file shares. Deploy updates the Docker services.
    Both use the pushed homelab commit. Backup can stop apps temporarily.
.EXAMPLE
    homelab status
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidateSet('setup', 'deploy', 'ssh', 'status', 'backup', 'storage')]
    [string]$Action
)
$ErrorActionPreference = 'Stop'

switch ($Action) {
    'ssh' { ssh homelab-server-local }

    'status' { ssh homelab-server-local 'docker ps -a' }

    { $_ -in 'setup', 'deploy' } {
        # Resolve the checkout because this command runs from ~/.local/bin.
        $root = mc show home
        if ($LASTEXITCODE -or !$root) { throw 'Cannot locate the Machine checkout.' }
        & "$root/config/modules/homelab/scripts/_deploy.ps1" -Action $Action
    }

    'backup' { ssh -t homelab-server-local 'cd ~/homelab && python3 -B scripts/server/backup.py' }

    'storage' { ssh -t homelab-server-local 'cd ~/homelab && python3 -B scripts/server/storage.py --usage' }
}
if ($LASTEXITCODE) { throw "homelab $Action failed (exit $LASTEXITCODE)." }
