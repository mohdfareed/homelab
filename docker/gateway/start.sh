#!/bin/sh
set -eu

# Work around tailscale/tailscale#21455 once per boot. Repeating this in a
# health check would undo an administrator's later decision to drain a Service.
_check_services() {
    # Tailscale omits advertised when true. A missing service or endpoint fails.
    state=$(timeout 5 tailscale serve get-config --all) || return 1
    printf '%s\n' "$state" | jq -e --argjson verify "$1" --slurpfile routes "$TS_SERVE_CONFIG" '
        .services as $live |
        all($routes[0].Services | to_entries[];
            $live[.key] as $service |
            all(.value.TCP | keys[]; $service.endpoints["tcp:" + .] != null) and
            ($verify == false or ($service | has("advertised") | not) or $service.advertised == true)
        )
    ' >/dev/null
}

if [ "${1:-}" = --advertise ]; then
    # Wait for this boot's tailnet connection and the asynchronous route update.
    until wget -q -T 3 -O /dev/null "http://$TS_LOCAL_ADDR_PORT/healthz" && _check_services false; do
        sleep 1
    done

    services=$(jq -er '.Services | keys | select(length > 0) | .[]' "$TS_SERVE_CONFIG")
    for service in $services; do
        timeout 5 tailscale serve advertise "$service"
    done
    _check_services true
    echo 'gateway: local service advertisements verified'
    exit 0
fi

# Render the private routes. Let containerboot receive shutdown signals directly.
sed "s/__TAILNET_NAME__/${TAILNET_NAME:?}/g" /config/serve.template.json > "$TS_SERVE_CONFIG"
(
    timeout 60 /bin/sh "$0" --advertise ||
        echo 'gateway: advertisement initialization failed or timed out; gateway remains running' >&2
) &
exec /usr/local/bin/containerboot
