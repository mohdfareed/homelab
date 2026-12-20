FROM tailscale/tailscale:latest
RUN apk add --no-cache jq
COPY start.sh /config/start.sh
COPY tailscale-serve.json /config/serve.template.json
