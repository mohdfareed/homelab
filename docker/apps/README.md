# App Store

Before deploying, reserve `apps` with `tag:homelab` only. The dashboard
links to `https://apps.<tailnet>.ts.net`. Clients need tailnet access
for the page, installation manifests and downloads.

Give the [apps project](compose.yaml) its own 1Password Environment.
Put the ID in [env.txt](env.txt) and give the service account
read access. Set `STORE_TOKEN` to a fine-grained token for the
`pple-app-releases` repo only. Grant Contents read for releases
and Actions read and write for dispatch and status. Only the running
catalog receives this token. Apple credentials stay in GitHub Actions.

> Rebuild the service to pick up published changes.
> New signed apps sync automatically.

Grant HTTPS to `svc:apps` on TCP 443 for browsing and installation. For
deployment, give each person their own GitHub ID in the Tailscale app
grant. See the [policy example](https://github.com/mohdfareed/machine/blob/main/config/modules/tailscale/tailscale.acl.jsonc).
The gateway forwards the identity and grant. The private workflow checks
app ownership or write access before building and again before signing.

Start apps before the gateway. Only the gateway and catalog should share
the apps network. The catalog trusts Serve's identity and capability
headers. Do not publish its port. The app cache is disposable.

Opening or refocusing the catalog checks GitHub Releases.
The server checks GitHub Releases on startup and every 30 seconds,
even when the catalog is closed.
