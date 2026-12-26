#!/bin/sh
set -eu

# Provision the dedicated VM with Ubuntu packages after storage is ready.
sudo apt-get update
sudo apt-get install -y docker.io docker-compose-v2 docker-buildx
sudo systemctl enable --now docker

# Setup can run before the current SSH session has Docker group access.
sudo docker info >/dev/null

# Reserve a stable address for the only container allowed to reach host SSH
# and Samba. Never replace a live network to resolve a subnet conflict.
networks=$(sudo docker network ls --format '{{.Name}}')
if ! printf '%s\n' "$networks" | grep -qx homelab; then
    sudo docker network create --subnet 172.30.247.0/24 --ip-range 172.30.247.128/25 \
        --opt com.docker.network.bridge.name=br-homelab homelab
fi

format='{{index .Options "com.docker.network.bridge.name"}}'
format="$format"' {{(index .IPAM.Config 0).Subnet}} {{(index .IPAM.Config 0).IPRange}}'
bridge=$(sudo docker network inspect homelab --format "$format")
if [ "$bridge" != 'br-homelab 172.30.247.0/24 172.30.247.128/25' ]; then
    echo 'The existing homelab network does not match the gateway firewall rules.' >&2
    exit 1
fi
