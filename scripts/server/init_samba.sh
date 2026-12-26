#!/bin/sh
set -eu

# =============================================================================
# MARK: Install file sharing
# =============================================================================

# Enforce private access before the package installer can start any listeners.
sh scripts/server/init_firewall.sh
config=/etc/samba/smb.conf
modules=$(dpkg-query -W -f='${Status}' samba-vfs-modules 2>/dev/null || true)
if ! command -v smbd >/dev/null || [ "$modules" != 'install ok installed' ]; then
    sudo apt-get update
    sudo apt-get install -y samba samba-vfs-modules
fi

# =============================================================================
# MARK: Configure declared shares
# =============================================================================

# Read Samba's effective settings. Leave stdin available for password prompts.
candidate=config/smb.conf
settings=$(testparm -s "$candidate")
shares=$(printf '%s\n' "$settings" | sed -n '/^\[global\]$/d; s/^\[\(.*\)\]$/\1/p')
printf '%s\n' "$shares" | grep -qx Drive || { echo 'Missing Drive share.' >&2; exit 1; }

# Give each share one non-login account and its own private directory.
while read -r name <&3; do
    printf '%s\n' "$name" | grep -Eq '^(Drive|TimeMachine-[A-Za-z0-9][A-Za-z0-9_-]*)$' ||
        { echo "Unknown share: $name" >&2; exit 1; }

    # Read the effective path and account before granting filesystem access.
    account=$(testparm -s --section-name="$name" \
        --parameter-name='valid users' "$candidate" 2>/dev/null)
    path=$(testparm -s --section-name="$name" \
        --parameter-name=path "$candidate" 2>/dev/null)

    case "$name" in
        Drive) expected=/srv/storage/Drive ;;
        TimeMachine-?*) expected=/srv/storage/Backups/TimeMachine/${name#TimeMachine-} ;;
    esac
    if [ "$path" != "$expected" ] || [ "$(realpath -m "$path")" != "$path" ] ||
        ! printf '%s\n' "$account" | grep -Eq '^[a-z][a-z0-9_-]*$'; then
        echo "Review the path and single account for $name." >&2
        exit 1
    fi

    # A name collision with a system account must never grant it SMB access.
    if entry=$(getent passwd "$account"); then
        case "$entry" in
            *":Homelab $name:"*:/usr/sbin/nologin) ;;
            *) echo "Refusing to reuse unrelated account $account." >&2; exit 1 ;;
        esac
    else
        sudo useradd --system --user-group --no-create-home --comment "Homelab $name" \
            --shell /usr/sbin/nologin "$account"
    fi

    # Existing files and ownership must survive a redeploy.
    if [ ! -d "$path" ]; then
        sudo install -d -m 0700 -o "$account" -g "$account" "$path"
    fi
    if [ "$(stat -c '%U:%a' "$path")" != "$account:700" ]; then
        echo "Review existing permissions for $path (expected $account, mode 0700)." >&2
        exit 1
    fi

    if ! sudo pdbedit -L -u "$account" >/dev/null 2>&1; then
        echo "Set the SMB password for $name ($account)."
        sudo smbpasswd -a "$account"
    fi
done 3<<EOF
$shares
EOF

# Keep a copy of the package defaults. Never silently replace a custom config.
if ! cmp -s "$candidate" "$config"; then
    if ! grep -qx '# Managed by homelab deploy' "$config"; then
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
