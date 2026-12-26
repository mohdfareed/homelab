#!/bin/sh
set -eu

# Use Ubuntu's Engine, Compose v2 and Buildx packages on a fresh server.
# Leave a working installation from Docker's own repository in place.
if ! docker compose version >/dev/null 2>&1 || ! docker buildx version >/dev/null 2>&1 ||
    ! command -v dockerd >/dev/null; then
    if dpkg-query -W docker-ce >/dev/null 2>&1; then
        echo 'Install the missing Docker CE Compose and Buildx plugins before deployment.' >&2
        exit 1
    fi
    sudo apt-get update
    sudo apt-get install -y docker.io docker-compose-v2 docker-buildx
fi

if ! systemctl is-enabled --quiet docker || ! systemctl is-active --quiet docker; then
    sudo systemctl enable --now docker
fi
docker info >/dev/null

# Reserve a stable address for the only container allowed to reach host SSH
# and Samba. Never replace a live network to resolve a subnet conflict.
networks=$(docker network ls --format '{{.Name}}')
if ! printf '%s\n' "$networks" | grep -qx homelab; then
    docker network create --subnet 172.30.247.0/24 --ip-range 172.30.247.128/25 \
        --opt com.docker.network.bridge.name=br-homelab homelab
fi

format='{{index .Options "com.docker.network.bridge.name"}}'
format="$format"' {{(index .IPAM.Config 0).Subnet}} {{(index .IPAM.Config 0).IPRange}}'
bridge=$(docker network inspect homelab --format "$format")
if [ "$bridge" != 'br-homelab 172.30.247.0/24 172.30.247.128/25' ]; then
    echo 'The existing homelab network does not match the gateway firewall rules.' >&2
    exit 1
fi
