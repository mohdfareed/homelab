#!/bin/sh
set -eu

# The SSH alias, installer and both Samba shares use this same Ubuntu login.
# shellcheck source=/dev/null
. /etc/os-release
if [ "$ID" != ubuntu ] || [ "$(id -un)" != homelab ] || [ -z "${SSH_CONNECTION:-}" ]; then
    echo 'Use homelab setup with the homelab login on Ubuntu Server.' >&2
    exit 1
fi

# Compose reads the server timezone after provisioning.
timezone=${1:?Missing host timezone}
current=$(timedatectl show --property=Timezone --value)
if [ "$current" != "$timezone" ]; then
    sudo timedatectl set-timezone "$timezone"
fi

# Fail before prompting for credentials if an older CLI shadows the package.
help=$(op run --help)
case "$help" in
    *--environment*) ;;
    *) echo 'Update 1Password CLI to 2.41.0 or newer.' >&2; exit 1 ;;
esac

# Cloud-init creates the group. The next SSH session inherits membership.
sudo usermod -aG docker homelab
