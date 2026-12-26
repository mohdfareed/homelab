#!/bin/sh
set -eu

# Require the Ubuntu Server package set and a normal, sudo-capable SSH login.
# shellcheck source=/dev/null
. /etc/os-release
if [ "$ID" != ubuntu ] || [ "$(id -u)" = 0 ] || [ -z "${SSH_CONNECTION:-}" ]; then
    echo 'Use homelab deploy with a non-root Ubuntu Server login.' >&2
    exit 1
fi

# Compose reads the server timezone after provisioning.
timezone=${1:?Missing host timezone}
current=$(timedatectl show --property=Timezone --value)
if [ "$current" != "$timezone" ]; then
    sudo timedatectl set-timezone "$timezone"
fi

# First boot provisions the packages. Repair missing tools using the configured
# APT sources without reinstalling packages on every deployment.
if ! command -v restic >/dev/null || ! command -v nft >/dev/null || ! command -v op >/dev/null; then
    sudo apt-get update
    sudo apt-get install -y restic nftables 1password-cli
fi

# Fail before prompting for credentials if an older CLI shadows the package.
help=$(op run --help)
case "$help" in
    *--environment*) ;;
    *) echo 'Update 1Password CLI to 2.41.0 or newer.' >&2; exit 1 ;;
esac

# Prepare a dedicated operator for Docker before opening the deployment session.
# Membership grants root-equivalent control of the server.
login=$(id -un)
groups=$(id -nG "$login")
case " $groups " in
    *" docker "*) ;;
    *)
        sudo groupadd --system --force docker
        sudo usermod -aG docker "$login"
        ;;
esac
