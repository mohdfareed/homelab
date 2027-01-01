# Homelab

This public repository also runs as the `config/modules/homelab` submodule
of `mohdfareed/machine`. It must remain usable as a standalone server checkout.

## Access and recovery

- **Before SSH, deployment or any live change**, the owner must review the
  repository changes and explicitly approve deployment. Review source without
  contacting the host. Even `homelab status` and `homelab storage` use SSH.
- For provisioning or service updates, read
  `.agents/skills/homelab-deployment/SKILL.md`. For backups or volume cleanup,
  read `.agents/skills/homelab-backup/SKILL.md`. Deleting volumes requires
  verified backups and separate approval for the named volumes.
- Preserve edits, media, runtime state and recovery copies. Never format
  disks, recursively change ownership, or reset or clean the server checkout.
  Never expose credentials or commit private values or generated state.

## Boundaries to preserve

- Keep VM provisioning and power changes opt-in through the host's machine
  scripts. The module alone gives Windows and macOS clients the controls.
  Keep server scripts independent of the host OS and `mc` imports. Deploy the
  exact pushed commit selected by the deploying computer, even if the branch moves.
- Verify the live filesystem UUID against the configured mount before creating
  storage directories. A missing HDD must leave management SSH usable without
  letting Docker or Samba write to the system disk. Preserve existing ownership,
  including the fixed container identity for Watchlist Sync.
- Keep services private. Use one Tailscale gateway and the independent VM
  management link. Never enable Funnel, publish container ports on the host
  or expose SSH or SMB to the LAN. Use `tag:homelab` for the gateway and
  Services. Grant user groups access to named Services and ports.
- Follow `docker/README.md` for new services. Keep service names out of the
  launcher and dashboard labels beside their apps. Use Usenet only through
  Weaver for media acquisition.
- On Ubuntu, use a 1Password service account and isolate each project's
  secrets. Check every project's access before modifying containers. Keep
  the token out of Compose and preserve the saved token until a replacement
  passes all checks. Never prompt for credentials on Docker failure.
  If a token is needed and a private prompt is unavailable, stop.

## Local changes

- Verify commands against `homelab.ps1` and the server entry point. State
  which host runs each step. Preserve parameter help, section markers and
  owner-written examples. Keep one-time migration work out of permanent setup.
- Use disposable data and mock credentials for local checks. When working
  inside Machine, follow its root `AGENTS.md` for repository checks.
  Distinguish local verification from testing the VM, storage and routes.
