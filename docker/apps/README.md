# App Store

Before deploying, reserve `apps` with `tag:homelab` only. The dashboard
links to `https://apps.<tailnet>.ts.net`. Clients need tailnet access
for the page, installation manifests and downloads.

Give the [apps project](compose.yaml) its own 1Password Environment.
Put the ID in [env.txt](env.txt) and give the service account
read access. Set `STORE_TOKEN` to a fine-grained GitHub token with read-only
Contents access to `mohdfareed/apple-app-store` alone. BuildKit uses it to
fetch the private source and the running catalog reads published releases.
The app cache is disposable. Signing keys stay in GitHub Actions.

For Deploy, add `PUBLISHER_CLIENT_ID` and a dedicated PEM key in
`PUBLISHER_PRIVATE_KEY` to the apps Environment. Use the Publisher GitHub
App with Actions write access only on the store. Apply the Tailscale policy
and start apps before the gateway. Only the gateway and catalog should
share the apps network because the catalog trusts Serve's capability header.

Opening or refocusing the catalog checks GitHub Releases.
The server checks GitHub Releases on startup and every 30 seconds,
even when the catalog is closed.
