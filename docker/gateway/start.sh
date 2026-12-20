#!/bin/sh
# Work around tailscale/tailscale#21455. Restore advertisements once after
# startup so a later administrative drain remains in effect.
_advertise() {
    ready_file=$1
    boot_pid=$2
    services=$(jq -er '.Services | keys | select(length > 0) | .[]' "$TS_SERVE_CONFIG") || return 1

    # containerboot can log readiness before the file watcher installs the routes.
    while kill -0 "$boot_pid" 2>/dev/null; do
        if [ -f "$ready_file" ] && _check_services false; then
            break
        fi
        sleep 1
    done
    kill -0 "$boot_pid" 2>/dev/null || return 1

    for service in $services; do
        timeout 5 tailscale serve advertise "$service" || return 1
    done
    _check_services true || return 1
    printf '%s\n' 'gateway: local service advertisements verified'
}

_check_services() {
    # Tailscale omits advertised when true. A missing service or endpoint fails.
    state=$(timeout 5 tailscale serve get-config --all) || return 1
    printf '%s\n' "$state" | jq -e --argjson verify "$1" --slurpfile routes "$TS_SERVE_CONFIG" '
        .services as $live |
        all($routes[0].Services | keys[];
            $live[.] as $service |
            ($service.endpoints["tcp:443"] != null) and
            ($verify == false or ($service | has("advertised") | not) or $service.advertised == true)
        )
    ' >/dev/null
}

if [ "${1:-}" = --advertise ]; then
    _advertise "$2" "$3"
    exit $?
fi

# =============================================================================
# MARK: Start and Supervise the Gateway
# =============================================================================

sed "s/__TAILNET_NAME__/${TAILNET_NAME:?}/g" /config/serve.template.json > "$TS_SERVE_CONFIG" || exit 1
runtime=$(mktemp -d /tmp/homelab-gateway.XXXXXX) || exit 1
mkfifo "$runtime/output" || exit 1

# Relay output immediately, keeping only this invocation's readiness marker.
(
    while IFS= read -r line; do
        printf '%s\n' "$line"
        case "$line" in
            'boot: '*' Startup complete, waiting for shutdown signal')
                : > "$runtime/ready"
                ;;
        esac
    done < "$runtime/output"
) &
log_pid=$!
/usr/local/bin/containerboot > "$runtime/output" 2>&1 &
boot_pid=$!
timeout 60 /bin/sh "$0" --advertise "$runtime/ready" "$boot_pid" &
init_pid=$!

# shellcheck disable=SC2329
_stop() {
    kill -TERM "$init_pid" "$boot_pid" 2>/dev/null || true
    wait "$init_pid" 2>/dev/null || true
    wait "$boot_pid" 2>/dev/null || true
    wait "$log_pid" 2>/dev/null || true
    exit 0
}

# shellcheck disable=SC2329
_cleanup() {
    rm -f "$runtime/output" "$runtime/ready"
    rmdir "$runtime"
}

trap _stop TERM INT
trap _cleanup 0

if ! wait "$init_pid"; then
    printf '%s\n' 'gateway: advertisement initialization failed or timed out; gateway remains running' >&2
fi
wait "$boot_pid"
result=$?
wait "$log_pid" 2>/dev/null || true
exit "$result"
