# Homelab

This public repository is also the `config/machines/homelab` submodule of
`mohdfareed/machine`. Keep host-specific deployment here.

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
- Follow `README.md` for storage and macOS Sharing and `docker/README.md` for
  project setup. Preserve owner-written commands, tables and diagrams. Keep
  reminders in the relevant notes. Use temporary checks for machine configuration
  and scripts. Permanent tests belong to the parent application's business logic.

## Storage and Compose

- The M1 runs services and stores databases and state locally. The PC supplies
  bulk media over SMB and keeps Docker for experiments. Both hosts stay awake.
  Use Usenet through Weaver only for media acquisition.
- Keep storage paths and service choices in configuration. Verify the real mount
  and required directories before startup. The launcher creates only the state
  root. Compose owns per-app bind directories. Avoid automatic transfers,
  storage controllers and parallel service trees.
- Discover visible immediate `docker/` children with `compose.yaml`. Run each
  project from its own directory on the shared external `homelab` network.
  Keep service names out of launcher code. Use `${VAR:?}` for required values.
  Put extension anchors first and named volumes last. Preserve section ordering.
- Use a separate `op run` per project with the 1Password CLI beta, ordered
  `env.txt` IDs and optional reference-only `secrets.env`. Prefer vault, item
  and field IDs. Keep the service-account token local and out of Compose.
  Never load another project's values, use desktop sign-in, or expose secrets
  to the general deployment environment.
- Preflight every project's references with a no-op child before runtime changes.
  Missing or rejected tokens may prompt privately in an interactive terminal.
  Preserve the saved token on decline or empty input. Recheck all projects
  after replacement. Stop on noninteractive failure. Docker errors never
  trigger credential prompts.

## Routing and access

- Use one Tailscale Services gateway with the official `tailscale/tailscale:latest`
  image and central static JSON routes. Derive the tailnet DNS name from config.
- Use `tag:homelab` for the gateway and all Services. Add `tag:media` only for
  family-accessible Services. Base access and auto-approval on these tags.
- Keep gateway, media and Homepage in separate projects. Use `dashboard` as
  the user-facing name and Tailscale Service identity for Homepage.
  Keep native labels beside each app and static entries for physical hosts.
  Keep ordinary additions in Compose and Tailscale Admin. Avoid sidecars,
  service generators and dependencies just to cross-check personal configuration.
