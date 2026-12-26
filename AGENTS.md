# Homelab

This public repository is also the `config/modules/homelab` submodule of
`mohdfareed/machine`. Keep reusable host provisioning, including the VM and
management link, here. Physical machine preferences belong in the parent manifest.

## Approval and preservation

- **Before SSH, deployment or any live change**, the owner must review the
  repository changes and explicitly approve deployment. A request to review
  configuration permits local inspection only.
- Preserve media, runtime state and recovery copies. Never expose credentials
  or commit tokens, private values, databases or machine-generated data.
  Keep services private to Tailscale. Never enable Funnel or publish host ports.
- For deployment read `.agents/skills/homelab-deployment/SKILL.md`. For backup
  or volume cleanup read `.agents/skills/homelab-backup/SKILL.md`. Pruning needs
  explicit approval for the unused volumes and verified backups.
- Follow `README.md` for Linux server storage and `docker/README.md` for
  project setup. Preserve owner-written commands, tables and diagrams. Keep
  migration steps out of permanent guides. Use temporary checks for machine configuration
  and scripts. Permanent tests belong to the parent application's business logic.

## Script readability

- Read changed help and docstrings against the whole command or function.
  Describe its purpose, inputs and effects. Explain unusual branches locally.
  Check examples against the launcher, including which host runs each step.
- Preserve section markers, parameter help and comments that explain decisions.
  Keep long argument lists easy to scan. Judge simplifications by the logic
  and maintenance they remove, never by the number of lines saved.

## Storage and Compose

- Keep server scripts independent of the host OS and Machine imports.
  Put Linux commands in `scripts/server/` and server settings in `config/`,
  including `config/systemd/` for units and `config/cloud-init/` for the installer.
  Use platform-specific top-level scripts for shared host settings such as AC sleep.
  Use Usenet through Weaver only for media acquisition.
- Fetch the exact pushed homelab commit selected on Windows. Preserve local
  changes on both sides. Never reset or clean the server checkout during deploy.
- Keep storage paths and service choices in configuration. Verify the mount
  before creating directories. Server initialization owns the mount, media
  layout, share permissions and fixed-UID watchlist state. Leave other app
  directories to Compose. Never format disks or recursively change ownership.
- Discover visible immediate `docker/` children with `compose.yaml`. Run each
  project from its own directory on the shared external `homelab` network.
  Keep service names out of launcher code. Use `${VAR:?}` for required values.
  Put extension anchors first and named volumes last. Preserve section ordering.
- Use a separate `op run` per project with the 1Password CLI 2.41.0 or newer, ordered
  `env.txt` IDs and optional reference-only `secrets.env`. Prefer vault, item
  and field IDs. Keep the service-account token local and out of Compose.
  On the server, use service-account authentication exclusively. Never load
  another project's values or expose secrets to the general deployment environment.
- Preflight every project's references with a no-op child before runtime changes.
  Missing or rejected tokens may prompt privately in an interactive terminal.
  Preserve the saved token on decline or empty input. Recheck all projects
  after replacement. Stop on noninteractive failure. Docker errors never
  trigger credential prompts.

## Routing and access

- Use one Tailscale Services gateway with the official `tailscale/tailscale:latest`
  image and central static JSON routes. Set the tailnet DNS suffix from `TAILNET_NAME`.
- Use `tag:homelab` for the gateway and all Services. Add `tag:media` only for
  family-accessible Services. Base access and auto-approval on these tags.
- Keep gateway, media and Homepage in separate projects. Use `dashboard` as
  the user-facing name and Tailscale Service identity for Homepage.
  Keep native labels beside each app and static entries for physical hosts.
  Keep ordinary additions in Compose and Tailscale Admin. Avoid sidecars,
  service generators and dependencies just to cross-check personal configuration.
