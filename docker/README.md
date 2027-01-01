# Compose setup

## Launcher and secrets

Create a [service account](https://github.com/mohdfareed/machine/blob/main/config/modules/onepass/README.md)
with read access to the Environments listed in each project's `env.txt`
and the vaults referenced by [gateway](gateway/secrets.env) and
[Homepage](homepage/secrets.env).

Each project loads its own Environments in file order, one ID per line.
Later entries take precedence. Use `secrets.env` for vault references only.

## Tailscale routing

1. Follow the [tailnet policy and Service setup](https://github.com/mohdfareed/machine/blob/main/config/modules/tailscale/README.md).
   Reserve the Services below with `tag:homelab`.
   Grant groups access by Service name and port in the tailnet policy.
2. Create a reusable [auth key](https://login.tailscale.com/admin/settings/keys)
   tagged `tag:homelab`. Pre-approval and ephemeral registration are optional.
   Store the key in the vault item referenced by `TS_DOCKER_AUTHKEY`.
3. Set `TAILNET_NAME` to the tailnet name without `.ts.net`. Use
   `__TAILNET_NAME__` in [route hostnames](gateway/tailscale-serve.json).

Use `homelab` for the Windows device in Tailscale. The VM's gateway
registers as `homelab-server`.

```env
# secrets.env (references, never secret values)
TAILNET_NAME="op://<vault-id>/<item-id>/<field-id>"
TS_DOCKER_AUTHKEY="op://<vault-id>/<item-id>/<field-id>"
```

| Service                    | Endpoint  | Use                                          |
| -------------------------- | --------- | -------------------------------------------- |
| `files`                    | `tcp:445` | Authenticated SMB for Drive and Time Machine |
| `dashboard`                | `tcp:443` | HTTPS website                                |
| `plex`, `scryer`, `weaver` | `tcp:443` | HTTPS website                                |
| `apps`                     | `tcp:443` | [Private Apple app store](apps/README.md)    |

### Gateway network

- Reserve `172.30.247.0/24` for the Docker bridge `br-homelab`. The gateway
  uses `172.30.247.2`. Dynamic addresses start in the upper half of the subnet.
  Setup stops if an existing `homelab` network has different settings.
- The [firewall rules](../config/homelab.nft) allow SMB and SSH from
  the gateway and SSH from the VM host on `management`.
- The gateway [checks Service advertisements](gateway/start.sh) once on
  startup to work around [Tailscale issue 21455](https://github.com/tailscale/tailscale/issues/21455).
  If a Service is unavailable after reboot, check `docker logs homelab-gateway`.

### Server access

- Use `ssh homelab-server` for Ubuntu OpenSSH. Port 22 belongs to the gateway
  device directly. Do not reserve a separate SSH Service.
- Verify SSH and SMB are unreachable from the LAN.
- Use OpenSSH keys and the separate SMB password for `homelab`. Tailscale SSH rules do
  not authenticate forwarded TCP connections.
- Use `homelab ssh` from the host or a configured machine even while the gateway is down.

## Deploy

After `homelab setup`, run `homelab deploy` from PowerShell on Windows or macOS.
Enter the 1Password service-account token when prompted. The server checks
each project's access before saving the token with owner-only permissions in
`~/.config/machine/credentials/1password-token`. If a check fails, decline
replacement to keep the saved token.

Deployment pulls the latest images and refreshes base images for local builds.
A failed pull stops deployment.

## Add a service

Define the app, storage mounts, and `homepage.*` dashboard labels in its Compose
file. For a new project, add a subdirectory with `compose.yaml` and `env.txt`
(which may be empty), and join its default network to the external `homelab`
network. Add `secrets.env` only when using vault references. For a user-facing
app, add its route in `gateway/tailscale-serve.json` and matching Service in Tailscale Admin.
Recreate the gateway after editing routes with `homelab deploy`.
