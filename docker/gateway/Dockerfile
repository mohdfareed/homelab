FROM tailscale/tailscale:v1.106.6
RUN apk add --no-cache jq
COPY start.sh /config/start.sh
COPY tailscale-serve.json /config/serve.template.json
