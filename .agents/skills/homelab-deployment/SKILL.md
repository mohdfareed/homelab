---
name: homelab-deployment
description: Review, deploy or verify the Ubuntu server's Compose projects, mounted storage and private Tailscale routing using the machine repository.
---

# Deploy the homelab

## Review locally

Read this repository's AGENTS.md, README.md and docker/README.md. Review the
submodule diff separately from the parent pointer. Check module.py, the affected
Compose files and relevant routes. Keep gateway, media and Homepage independent.
Summarize affected services, storage and access changes.

**Stop before SSH, deployment or any live change until the owner has reviewed
the changes and explicitly approved deployment.** Do not infer approval from
the presence of this skill or access to a machine.

## Verify prerequisites on the approved host

Check the submodule revision and the staged, unstaged and untracked files in
`config/`, `docker/` and `scripts/server/`. The homelab commit must be available
on GitHub. Never push on the owner's behalf without explicit authorization.
Check first-boot cloud-init status. Preserve any edits in `~/homelab/`.
Verify the Windows SSH link uses the internal IPv4 /30. Check the storage
UUID, existing mount and directory ownership, Docker subnet, declared SMB
accounts and existing firewall and Samba rules. Deployment can change fstab,
packages, Docker group membership, input rules and file shares. Keep console
access available while verifying a fresh SSH connection.

## Deploy and verify

Run `homelab deploy` only for an approved stack deployment. Check the
reported Git revision against `git -C ~/homelab rev-parse HEAD` on Ubuntu.
Checkout precedes service updates, so check `homelab status`
even after a failed run. Compose may have updated individual containers.
Check health, actual mounts and private routes. Verify server automatic startup,
missing-storage protection and reboot recovery before claiming readiness.
Get separate authorization for disruptive tests.
