#!/usr/bin/env pwsh
param([Parameter(Mandatory)][ValidateSet('setup', 'deploy')][string]$Action)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

# =============================================================================
# MARK: Select the homelab revision
# =============================================================================

# The saved machine selection can be newer than this shell's MC_ID.
if ($Action -eq 'setup' -and (mc show id) -ne 'homelab') {
    throw 'Run homelab setup on the VM host.'
}

# Deploy the local homelab commit, even if the remote branch advances.
$module = Split-Path $PSScriptRoot
if (!(Test-Path -LiteralPath (Join-Path $module '.git'))) {
    throw 'Missing homelab submodule. Run mc sync first.'
}

# Refuse to silently omit staged, modified or untracked server files.
if (git -C $module status --porcelain --untracked-files=all -- config docker scripts/server) {
    throw 'Commit and push server changes or set them aside before deploying.'
}

$revision = git -C $module rev-parse --verify HEAD
if ($revision -notmatch '^[0-9a-f]{40}$') { throw 'Invalid homelab revision.' }

$arguments = "$($Action.ToLowerInvariant()) $revision"
if ($Action -eq 'setup') {
    # Ubuntu expects an IANA name, including the region's daylight saving rules.
    $timezone = $env:MC_HOMELAB_TIMEZONE
    if (!$timezone) {
        $local = [TimeZoneInfo]::Local
        $timezone = $local.Id
        if (!$local.HasIanaId -and ![TimeZoneInfo]::TryConvertWindowsIdToIanaId($local.Id, [ref]$timezone)) {
            throw 'Set MC_HOMELAB_TIMEZONE to an IANA timezone such as America/New_York.'
        }
    }

    # SSH passes the argument through the server's login shell.
    if ($timezone -cnotmatch '\A[A-Za-z][A-Za-z0-9_+-]*(/[A-Za-z0-9_+-]+)*\z') {
        throw 'Invalid timezone name. Use an IANA name such as America/New_York.'
    }
    $arguments += " $timezone"
}

# =============================================================================
# MARK: Deploy the selected revision
# =============================================================================

# Read the launcher from the same revision. Send it as the remote command so
# the terminal remains available for sudo and first-run password prompts.
$launcher = git -C $module show "${revision}:scripts/server/bootstrap.sh"
$command = @(
    "set -- $arguments"
    $launcher
) -join "`n"

Write-Host "Homelab $Action ($revision)"
ssh -t homelab-server-local $command
