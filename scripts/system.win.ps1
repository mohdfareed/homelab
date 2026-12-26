#!/usr/bin/env pwsh
$ErrorActionPreference = 'Stop'

# Keep the server awake on AC without changing display or battery timeouts.
powercfg.exe /change standby-timeout-ac 0
if ($LASTEXITCODE) { throw 'Could not disable automatic sleep on AC.' }
