#!/usr/bin/env pwsh

<#
.SYNOPSIS
    Create the Ubuntu VM or update its startup policy.
.DESCRIPTION
    New VMs use the latest Ubuntu Server LTS installer. An interrupted setup
    can resume from the offline installer VM. An installed server receives
    only startup and shutdown policy updates.

    Use -WhatIf to check local inputs without elevation, downloads or VM changes.
.PARAMETER Directory
    Directory for a new VM. Defaults to HOMELAB_VM_DIR or C:\VMs.
.PARAMETER UbuntuIso
    Trusted local installer. Set HOMELAB_UBUNTU_ISO to skip the download.
.PARAMETER Architecture
    Override native installer selection with HOMELAB_UBUNTU_ARCH (amd64 or arm64).
.PARAMETER Admin
    Used internally when the script relaunches with elevated permissions.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Directory = $env:HOMELAB_VM_DIR,
    [string]$UbuntuIso = $env:HOMELAB_UBUNTU_ISO,
    [ValidateSet('', 'amd64', 'arm64')][string]$Architecture = $env:HOMELAB_UBUNTU_ARCH,
    [switch]$Admin
)
$ErrorActionPreference = 'Stop'
$name = 'homelab-server'

# =============================================================================
# MARK: Check Hyper-V access
# =============================================================================

# A standalone homelab deploy can run before Docker Desktop has enabled Hyper-V.
if (!$Admin -and !$WhatIfPreference) {
    & "$env:MC_SCRIPTS/enable_features.ps1" -Features 'Microsoft-Hyper-V-All' -All
}

# Hyper-V may still be waiting for the first reboot after feature installation.
$service = Get-Service -Name vmms -ErrorAction SilentlyContinue
if ($service.Status -ne 'Running') {
    Write-Host 'Hyper-V is unavailable. Reboot and run deployment again.'
    return
}

# Forward the caller's resolved paths across the elevation boundary.
if (!$Admin -and !$WhatIfPreference) {
    $options = @()
    if ($Directory) { $options += @('-Directory', $Directory) }
    if ($UbuntuIso) { $options += @('-UbuntuIso', $UbuntuIso) }
    if ($Architecture) { $options += @('-Architecture', $Architecture) }

    & "$env:MC_SCRIPTS/elevate.ps1" -Script $PSCommandPath `
        -Shell pwsh `
        -Arguments $options
    return
}

# =============================================================================
# MARK: Configure automatic startup
# =============================================================================

$machines = Get-VM
$vm = $machines | Where-Object Name -eq $name
$startup = @{
    AutomaticStartAction = 'Start'
    AutomaticStopAction = 'ShutDown'
    AutomaticCheckpointsEnabled = $false
}

# Leave the installed VM's disks, power state and adapters alone.
if ($vm) {
    $needsUpdate = $vm.AutomaticStartAction -ne 'Start' -or
        $vm.AutomaticStopAction -ne 'ShutDown' -or
        $vm.AutomaticCheckpointsEnabled

    if ($needsUpdate -and $PSCmdlet.ShouldProcess($name, 'Update the VM startup policy')) {
        Set-VM -VM $vm @startup
    }
    return
}

# =============================================================================
# MARK: Validate the installation inputs
# =============================================================================

# Resolve paths without creating anything during a preview.
if (!$Directory) { $Directory = 'C:\VMs' }
$root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Directory)
$disk = Join-Path $root "$name.vhdx"
$seed = Join-Path $root "$name-cidata.iso"

# Resume only an offline installer VM with the expected single system disk.
$pending = "$name-setup"
$vm = $machines | Where-Object Name -eq $pending
if ($vm) {
    $drives = @(Get-VMHardDiskDrive -VM $vm)
    if ($vm.State -ne 'Off' -or $drives.Count -ne 1 -or $drives[0].Path -ne $disk) {
        throw "Review the state and disks of $pending in Hyper-V Manager."
    }
} elseif ((Test-Path -LiteralPath $disk) -or (Test-Path -LiteralPath $seed)) {
    throw "Refusing to overwrite existing installation files in $root."
}

# Use the OS architecture even when PowerShell itself runs under emulation.
if (!$Architecture) {
    $Architecture = switch ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture) {
        'X64' { 'amd64' }
        'Arm64' { 'arm64' }
        default { throw "Unsupported Ubuntu host architecture: $_" }
    }
}

# The installer uses the Default Switch for internet access.
$internet = Get-VMSwitch -Name 'Default Switch'

if ($UbuntuIso) {
    $iso = Get-Item -LiteralPath $UbuntuIso
    if ($iso.PSIsContainer -or $iso.Extension -ne '.iso') { throw 'Choose an Ubuntu installer ISO.' }
}

# =============================================================================
# MARK: Reserve the private management link
# =============================================================================

# The SSH alias and Ubuntu installer use the two endpoints of this /30.
$management = 'homelab-management'
$alias = "vEthernet ($management)"
$address = '192.168.247.1'
$network = [Net.IPNetwork]::Parse('192.168.247.0/30')
$internal = Get-VMSwitch | Where-Object Name -eq $management
if ($internal) {
    if ($internal.SwitchType -ne 'Internal') {
        throw "Expected a dedicated internal switch named $management."
    }

    # The installer may already own the private link after a failed setup.
    $peers = Get-VMNetworkAdapter -All | Where-Object {
        !$_.IsManagementOs -and $_.SwitchName -eq $management -and (!$vm -or $_.VMId -ne $vm.Id)
    }
    if ($peers) { throw "Another VM is already using $management." }
}

# Never shadow an existing LAN, VPN or virtual network route.
foreach ($route in Get-NetRoute -AddressFamily IPv4) {
    if ($route.DestinationPrefix -eq '0.0.0.0/0') { continue }
    if ($internal -and $route.InterfaceAlias -eq $alias) { continue }

    $other = [Net.IPNetwork]::Parse($route.DestinationPrefix)
    if ($other.Contains($network.BaseAddress) -or $network.Contains($other.BaseAddress)) {
        throw "Management subnet overlaps $($route.DestinationPrefix) on $($route.InterfaceAlias)."
    }
}

if (!$PSCmdlet.ShouldProcess($disk, 'Prepare the installer and create the private link and VM')) {
    return
}

# Finish the download before making any changes to Hyper-V.
[void][IO.Directory]::CreateDirectory($root)
if (!$UbuntuIso) {
    $iso = & "$PSScriptRoot/_ubuntu.win.ps1" -Directory $root -Architecture $Architecture
}

if (!$internal) {
    New-VMSwitch -Name $management -SwitchType Internal | Out-Null
}

# Hyper-V can return before Windows registers the host adapter.
foreach ($attempt in 1..20) {
    $adapter = Get-NetAdapter -Name $alias -ErrorAction SilentlyContinue
    if ($adapter) { break }
    Start-Sleep -Milliseconds 500
}
if (!$adapter) { throw "Missing host adapter: $alias" }

$assigned = Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
    $_.InterfaceIndex -eq $adapter.ifIndex -and $_.IPAddress -notlike '169.254.*'
}
if (!$assigned) {
    New-NetIPAddress -InterfaceIndex $adapter.ifIndex -IPAddress $address -PrefixLength 30 | Out-Null
} elseif (@($assigned).Count -ne 1 -or $assigned.IPAddress -ne $address -or $assigned.PrefixLength -ne 30) {
    throw "Review the existing IPv4 configuration on $alias."
}

# =============================================================================
# MARK: Create the server
# =============================================================================

# A failed setup keeps its temporary name. Never recreate or resize its disk.
if (!$vm) {
    $vmOptions = @{
        Name = $pending
        Generation = 2
        MemoryStartupBytes = 4GB
        Path = $root
        NewVHDPath = $disk
        NewVHDSizeBytes = 100GB
        SwitchName = $internet.Name
    }
    $vm = New-VM @vmOptions
}

# Derive stable, locally administered addresses so retries match the seed.
$id = $vm.Id.ToString('N')
$internetMac = '02' + $id.Substring(0, 10)
$managementMac = '06' + $id.Substring(0, 10)

# Configure only the internet adapter when both adapters already exist.
$adapters = Get-VMNetworkAdapter -VM $vm
$external = @($adapters | Where-Object SwitchName -eq $internet.Name)
if ($external.Count -ne 1) { throw "Check the Default Switch adapter on $pending." }
Set-VMNetworkAdapter -VMNetworkAdapter $external[0] -StaticMacAddress $internetMac
if ($adapters.SwitchName -notcontains $management) {
    Add-VMNetworkAdapter -VM $vm -Name Management `
        -SwitchName $management `
        -StaticMacAddress $managementMac
}

# Netplan identifies both adapters by the addresses written into the seed ISO.
if (!(Test-Path -LiteralPath $seed)) {
    & "$PSScriptRoot/_seed.win.ps1" -Path $seed `
        -Architecture $Architecture `
        -InternetMac ($internetMac -replace '(..)(?=.)', '$1:') `
        -ManagementMac ($managementMac -replace '(..)(?=.)', '$1:')
}

# Reuse attached media after an interrupted setup.
$drives = Get-VMDvdDrive -VM $vm
$dvd = $drives | Where-Object Path -eq $iso.FullName
if (!$dvd) {
    $dvd = Add-VMDvdDrive -VM $vm -Path $iso.FullName -Passthru
}
if ($drives.Path -notcontains $seed) {
    Add-VMDvdDrive -VM $vm -Path $seed
}

# Boot the signed Ubuntu installer with the Linux-compatible Secure Boot template.
Set-VMFirmware -VM $vm `
    -EnableSecureBoot On `
    -SecureBootTemplate MicrosoftUEFICertificateAuthority `
    -FirstBootDevice $dvd

# Keep the temporary name and disable automatic boot until startup succeeds.
Set-VM -VM $vm -ProcessorCount 4 `
    -AutomaticStartAction Nothing `
    -AutomaticCheckpointsEnabled $false
Start-VM -VM $vm
Rename-VM -VM $vm -NewName $name
Set-VM -Name $name @startup
Write-Host "Open $name in Hyper-V Manager to confirm storage and identity, then eject both ISOs."
