#!/bin/sh
set -eu

_fail() {
    echo "$*" >&2
    exit 1
}

# =============================================================================
# MARK: Identify the storage filesystem
# =============================================================================

root=/srv/storage
[ "$(realpath -m "$root")" = "$root" ] || _fail "Redirected mount point: $root"

# Read the whole table first. A read error must not look like a missing entry.
table=$(findmnt --fstab -nro TARGET,SOURCE)
source=$(printf '%s\n' "$table" | awk -v path="$root" '$1 == path {print $2}')
if [ -n "$source" ]; then
    case "$source" in
        UUID=*) uuid=${source#UUID=} ;;
        *) _fail "Use a UUID entry for $root in /etc/fstab." ;;
    esac
else
    # Never infer a data disk from its size, label or enumeration order.
    mountpoint -q "$root" && _fail "Review the existing mount at $root before deployment."
    lsblk -o NAME,SIZE,FSTYPE,UUID,MOUNTPOINTS
    printf 'Storage filesystem UUID (existing ext4 or XFS): '
    read -r uuid
fi
case "$uuid" in
    ''|*[!a-fA-F0-9-]*) _fail 'Invalid filesystem UUID.' ;;
esac

if ! mountpoint -q "$root"; then
    device=$(sudo blkid -U "$uuid") || _fail 'Storage filesystem not found.'
    if findmnt --source "$device" >/dev/null ||
        { [ -z "$source" ] && findmnt --fstab --evaluate --source "$device" >/dev/null; }; then
        _fail "$device is already mounted or assigned elsewhere."
    fi
    type=$(sudo blkid -s TYPE -o value "$device")
    case "$type" in
        ext4|xfs) ;;
        *) _fail "Unsupported storage filesystem: $type" ;;
    esac

    # Refuse to hide files left on the system disk under the mount point.
    sudo mkdir -p "$root"
    contents=$(sudo ls -A "$root")
    [ -z "$contents" ] || _fail "Nonempty mount point: $root"
    if [ -z "$source" ]; then
        printf '\nUUID=%s %s %s defaults,nofail 0 0\n' "$uuid" "$root" "$type" |
            sudo tee -a /etc/fstab >/dev/null
    fi
    sudo systemctl daemon-reload
    sudo mount "$root"
fi

# Verify the live disk before creating even the first directory.
python3 scripts/server/storage.py

# =============================================================================
# MARK: Prepare directories
# =============================================================================

# Assign ownership only on creation. Existing libraries and restored data
# must keep their permissions, even when a deployment cannot use them.
_directory() {
    [ "$(realpath -m "$1")" = "$1" ] || _fail "Redirected directory: $1"
    if [ ! -d "$1" ]; then
        sudo install -d -m "$2" -o "$3" -g "$4" "$1"
    fi
}

uid=$(id -u)
gid=$(id -g)
_directory "$root/.capacity" 0755 root root
contents=$(sudo ls -A "$root/.capacity")
[ -z "$contents" ] || _fail 'Homepage requires an empty .capacity directory.'

_directory "$root/Backups" 0755 root root
_directory "$root/Backups/Homelab" 0755 root root
_directory "$root/Backups/TimeMachine" 0755 root root

# The deploying user creates the library folders under Media in check_storage.
_directory "$root/Media" 0755 "$uid" "$gid"

# watchlist-sync uses a fixed container identity instead of the login UID.
_directory "$HOME/.homelab" 0700 "$uid" "$gid"
_directory "$HOME/.homelab/watchlist-sync" 0700 10001 10001
[ "$(stat -c '%u:%g' "$HOME/.homelab/watchlist-sync")" = 10001:10001 ] ||
    _fail 'Expected watchlist-sync state to belong to 10001:10001.'

# Install both dependencies before apt can start either daemon.
for service in docker smbd; do
    target="/etc/systemd/system/$service.service.d/storage.conf"
    sudo install -D -m 0644 config/systemd/storage.conf "$target"
done
sudo systemctl daemon-reload
