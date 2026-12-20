---
name: homelab-deployment
description: Review, deploy or verify the M1 homelab's Compose projects, SMB storage and private Tailscale routing using the machine repository.
---

# Deploy the homelab

## Review locally

Read this repository's AGENTS.md, README.md and docker/README.md. Review the
submodule diff separately from the parent pointer. Check machine.py, the affected
Compose files and relevant routes. Keep gateway, media and Homepage independent.
Summarize affected services, storage and access changes.

**Stop before SSH, deployment or any live change until the owner has reviewed
the changes and explicitly approved deployment.** Do not infer approval from
the presence of this skill or access to a machine.

## Verify prerequisites on the approved host

- Confirm the target is the M1 and the intended checkout is present. Check
  `mc show home`, `mc show -m homelab` and `mc validate -m homelab`.
- Each macOS deployment requires owner review of System Settings → General →
  Sharing, including shared folders, permissions and remote access.
- Confirm the PC share is actually mounted at `MC_HOMELAB_MEDIA_DIR`, writable
  and contains all directories listed in README.md. Stop if the mount is missing.
  Check Docker Desktop access to both storage paths and first-launch setup.
- Preview with `mc deploy -m homelab -n`. Check the entire deployment scope.
  A preview does not run storage or secret preflights.

## Deploy and verify

Run `mc deploy -m homelab` only within the reviewed scope. Use the existing
launcher and its per-project credential checks. Never print resolved secrets.
Stop on a failed preflight or deployment and identify the failing phase.

Check service health, mount use and private routes. Verify SMB reconnection,
Docker startup and reboot recovery natively before reporting full readiness.
Do not initiate disruptive recovery tests without authorization. Record any
unverified restart behavior or outstanding owner checks.
