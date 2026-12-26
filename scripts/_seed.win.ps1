#!/usr/bin/env pwsh

# Build a NoCloud seed for the Ubuntu installer using Windows' built-in ISO writer.
param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)][ValidateSet('amd64', 'arm64')][string]$Architecture,
    [Parameter(Mandatory)][string]$InternetMac,
    [Parameter(Mandatory)][string]$ManagementMac
)
$ErrorActionPreference = 'Stop'

# =============================================================================
# MARK: Render installer settings
# =============================================================================

# Use the same public-key allowlist as the SSH module. Fail before booting
# an installer with password authentication disabled and no usable keys.
$allowlist = Join-Path $PSScriptRoot '../../ssh/authorized_keys'
$keys = @(Get-Content -LiteralPath $allowlist | Where-Object { $_ -match '^\s*[^#\s]' })
if (!$keys.Count) { throw 'The SSH public-key allowlist is empty.' }
foreach ($key in $keys) {
    if ($key -notmatch '^(ssh-|ecdsa-|sk-)\S+\s+[A-Za-z0-9+/]+=*(\s|$)') {
        throw 'Expected a plain SSH public key in the shared allowlist.'
    }
    $key | ssh-keygen -lf - | Out-Null
    if ($LASTEXITCODE) { throw 'Invalid key in the shared SSH allowlist.' }
}

# JSON is valid YAML and keeps key comments from changing the document.
$template = Get-Content -Raw -LiteralPath "$PSScriptRoot/../config/cloud-init/user-data"
$data = $template.Replace('__ARCH__', $Architecture.ToLowerInvariant())
$data = $data.Replace('__INTERNET_MAC__', $InternetMac)
$data = $data.Replace('__MANAGEMENT_MAC__', $ManagementMac)
$data = $data.Replace('__PUBLIC_KEYS__', (ConvertTo-Json -InputObject $keys -Compress))

# =============================================================================
# MARK: Create installation media
# =============================================================================

# Joliet preserves the exact filenames cloud-init expects on the CIDATA disc.
$source = [IO.Directory]::CreateTempSubdirectory('homelab-')
try {
    [IO.File]::WriteAllText("$source/user-data", $data.Replace("`r", ''))
    [IO.File]::WriteAllText("$source/meta-data", "instance-id: homelab-server`n")

    $image = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
    $image.FileSystemsToCreate = 3  # ISO 9660 and Joliet.
    $image.StageFiles = $true
    $image.VolumeName = 'CIDATA'
    $image.Root.AddTree($source.FullName, $false)
    $result = $image.CreateResultImage()

    # IMAPI returns a COM IStream. Read the small image in one block and
    # verify its length before creating a new file beside the virtual disk.
    $buffer = [byte[]]::new($result.TotalBlocks * $result.BlockSize)
    $read = [System.Runtime.InteropServices.ComTypes.IStream].GetMethod('Read')
    $count = [Runtime.InteropServices.Marshal]::AllocHGlobal(4)
    try {
        $read.Invoke($result.ImageStream, @($buffer, $buffer.Length, $count))
        if ([Runtime.InteropServices.Marshal]::ReadInt32($count) -ne $buffer.Length) {
            throw 'Incomplete cloud-init ISO.'
        }
    } finally {
        [Runtime.InteropServices.Marshal]::FreeHGlobal($count)
    }

    # A retry can reuse the seed only after the entire image has been written.
    $partial = "$Path.$([guid]::NewGuid()).partial"
    try {
        [IO.File]::WriteAllBytes($partial, $buffer)
        [IO.File]::Move($partial, $Path)
    } finally {
        [IO.File]::Delete($partial)
    }
} finally {
    $source.Delete($true)
}
