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

Check the submodule revision and all pending changes, including the Windows
launcher and provisioning scripts. Verify that the selected homelab commit
is available on GitHub. Never push without explicit authorization.
Preserve any edits in `~/homelab/`.

For provisioning, check cloud-init, the private SSH link, storage UUID,
mount and ownership, Docker subnet and existing firewall and Samba rules.
Keep console access available while verifying a new SSH connection after
setup. For service updates, check the storage mount and active firewall
before deployment.

## Deploy and verify

Run `homelab setup` only for approved server provisioning.
Run `homelab deploy` only for an approved stack deployment. Check the
reported Git revision against `git -C ~/homelab rev-parse HEAD` on Ubuntu.
Checkout precedes service updates, so check `homelab status`
even after a failed run. Compose may have updated individual containers.
Check health, actual mounts and private routes. Verify server automatic startup,
missing-storage protection and reboot recovery before claiming readiness.
Get separate authorization for disruptive tests.
