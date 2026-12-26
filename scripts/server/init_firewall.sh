#!/bin/sh
set -eu

# Never apply rules that would cut off the Windows management connection.
case "${SSH_CONNECTION:-}" in
    "192.168.247.1 "*" 192.168.247.2 22") ;;
    *) echo 'Deploy over the private Windows management link.' >&2; exit 1 ;;
esac
addresses=$(ip -o -4 address show dev management)
printf '%s\n' "$addresses" | grep -Eq ' inet 192\.168\.247\.2/30( |$)' || {
    echo 'Expected 192.168.247.2/30 on the management adapter.' >&2
    exit 1
}

# Validate before installing. Reload only our table without stopping Samba.
rules=config/homelab.nft
unit=homelab-firewall.service
sudo nft --check -f "$rules"
sudo install -m 0644 "$rules" /etc/homelab.nft
sudo install -m 0644 "config/systemd/$unit" "/etc/systemd/system/$unit"
sudo install -D -m 0644 config/systemd/samba.conf /etc/systemd/system/smbd.service.d/firewall.conf
sudo systemctl enable "$unit"
sudo systemctl reload-or-restart "$unit"
