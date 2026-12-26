#!/bin/sh
set -eu

# The firewall and storage dependencies are installed before Samba can start.
config=/etc/samba/smb.conf
candidate=config/smb.conf
sudo apt-get install -y samba samba-vfs-modules
testparm -s "$candidate" >/dev/null

# =============================================================================
# MARK: Share the existing Ubuntu login
# =============================================================================

# Leave restored files alone. Restrict the roots of both shares to their owner.
for path in /srv/storage/Drive /srv/storage/Backups/TimeMachine; do
    if [ "$(realpath -m "$path")" != "$path" ]; then
        echo "Refusing redirected share: $path" >&2
        exit 1
    fi
    if [ ! -d "$path" ]; then
        sudo install -d -m 0700 -o homelab -g homelab "$path"
    fi
    if [ "$(stat -c '%U:%a' "$path")" != 'homelab:700' ]; then
        echo "Review $path (expected homelab, mode 0700)." >&2
        exit 1
    fi
done

# Samba stores its own password even when the Linux account already exists.
if ! sudo pdbedit -L -u homelab >/dev/null 2>&1; then
    echo 'Set the SMB password for homelab (Drive and Time Machine).'
    sudo smbpasswd -a homelab
fi

# Keep a copy of the package defaults. Never silently replace a custom config.
if ! cmp -s "$candidate" "$config"; then
    if ! grep -qx '# Managed by homelab setup' "$config"; then
        printf 'Preserve %s as smb.conf.original and replace it with the declared shares? [y/N] ' "$config"
        read -r answer
        [ "$answer" = y ] || exit 1
        sudo test ! -e "$config.original"
        sudo cp -p "$config" "$config.original"
    fi
    sudo install -m 0644 "$candidate" "$config"
    sudo systemctl restart smbd
fi
if ! systemctl is-enabled --quiet smbd || ! systemctl is-active --quiet smbd; then
    sudo systemctl enable --now smbd
fi
