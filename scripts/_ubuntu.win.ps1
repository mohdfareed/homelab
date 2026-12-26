#!/usr/bin/env pwsh

<#
.SYNOPSIS
    Return a verified Ubuntu Server LTS installer for a new Hyper-V VM.
.PARAMETER Directory
    Cache the ISO beside the VM so a failed setup can reuse the download.
.PARAMETER Architecture
    Ubuntu image architecture selected for the VM and its package sources.
#>
param(
    [Parameter(Mandatory)][string]$Directory,
    [Parameter(Mandatory)][ValidateSet('amd64', 'arm64')][string]$Architecture
)
$ErrorActionPreference = 'Stop'

# Ubuntu can publish several point releases in the same checksum list.
$releases = Invoke-RestMethod 'https://changelogs.ubuntu.com/meta-release-lts'
$versions = foreach ($entry in $releases -split '\r?\n\r?\n') {
    if ($entry -match '(?m)^Supported: 1\r?$' -and
        $entry -match '(?m)^Version: (\d{2}\.\d{2}(?:\.\d+)?) LTS\r?$') {
        $Matches[1]
    }
}
$version = $versions | Sort-Object { [version]$_ } -Descending | Select-Object -First 1
if (!$version) { throw 'Could not identify a supported Ubuntu LTS release.' }

# Canonical publishes ARM server images on a separate mirror.
$base = if ($Architecture -eq 'arm64') {
    "https://cdimage.ubuntu.com/releases/$version/release"
} else {
    "https://releases.ubuntu.com/$version"
}
$name = "ubuntu-$version-live-server-$($Architecture.ToLowerInvariant()).iso"
$checksums = Invoke-RestMethod "$base/SHA256SUMS"
if ($checksums -notmatch "(?m)^([a-f0-9]{64}) [ *]$([regex]::Escape($name))\r?$") {
    throw "Missing Ubuntu checksum for $name."
}
$expected = $Matches[1]

# Validate cached files too. Only publish a new ISO after verification.
$path = Join-Path $Directory $name
$partial = "$path.$([guid]::NewGuid()).partial"
try {
    $source = $path
    if (!(Test-Path -LiteralPath $path)) {
        Write-Host "Downloading $name..."
        $source = $partial
        Invoke-WebRequest "$base/$name" -OutFile $partial
    }

    if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $expected) {
        throw "Ubuntu SHA256 mismatch: $source"
    }
    if ($source -eq $partial) { [IO.File]::Move($partial, $path) }
    Get-Item -LiteralPath $path
} finally {
    if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial }
}
