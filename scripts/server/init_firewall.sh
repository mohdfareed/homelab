#!/bin/sh
set -eu

# Validate before installing. Reload only our table without stopping Samba.
rules=config/homelab.nft
unit=homelab-firewall.service
sudo nft --check -f "$rules"
sudo install -m 0644 "$rules" /etc/homelab.nft
sudo install -m 0644 "config/systemd/$unit" "/etc/systemd/system/$unit"
sudo install -D -m 0644 config/systemd/samba.conf /etc/systemd/system/smbd.service.d/firewall.conf
sudo systemctl enable "$unit"
sudo systemctl reload-or-restart "$unit"
