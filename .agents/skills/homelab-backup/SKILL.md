---
name: homelab-backup
description: Run or verify a homelab Restic backup, check restore coverage, or assess Docker volumes for cleanup on Ubuntu.
---

# Back up homelab state

Read the storage and recovery steps in `README.md`. Before SSH or live
changes, require owner review of repository changes and explicit deployment
approval. Confirm the backup scope and acceptable downtime.

## Match the backup to the data

- `homelab backup` snapshots the Ubuntu user's `~/.homelab` on one filesystem.
  It excludes Plex cache and logs. It does **not** cover Docker volumes
  (including gateway identity), media, Drive or Time Machine.
- For other data, identify the actual binds, volumes and consumers, including
  stopped containers. Use a consistent, application-specific backup where
  needed. Protect credential-bearing copies and preserve existing backups.

## Run the approved backup

1. Verify the storage UUID, free space and initialized Restic repository at
   `/srv/storage/Backups/Homelab`. Keep the recovery password separately.
2. Record running writers. From Windows or macOS, `homelab backup` stops containers
   with overlapping writable bind mounts without prompting. Account for
   any non-container writers separately.
3. Check `homelab status` even after failure. Verify the original writers
   resumed and are healthy. Confirm the new snapshot and test an isolated
   restore of the required files or databases. A metadata check alone
   cannot establish recoverability.

## Before removing volumes

Retain snapshots. For each candidate, verify its own recovery copy and
get explicit approval by name. Recheck all attachments immediately before
deletion. Skip changed, attached or uncertain volumes. Never run a blanket
prune. A backup request alone authorizes no deletion.
