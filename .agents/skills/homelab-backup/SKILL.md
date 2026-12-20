---
name: homelab-backup
description: Plan or perform an on-demand homelab backup, verify recovery copies, or assess Docker volume cleanup. Use existing tools and preserve media.
---

# Back up homelab state

Read the homelab AGENTS.md and storage notes in README.md. Before SSH or any
live change, require owner review of repository changes and explicit deployment
approval. Confirm the backup scope and destination. Backup authorization alone
does not authorize pruning.

## Inventory and capture

1. Identify configuration, bind mounts, named and anonymous volumes, databases
   and every consumer, including stopped containers. Distinguish local state
   from SMB media. Record which services are running.
2. Check destination capacity and permissions. Protect credential-bearing
   copies. Keep existing recovery copies intact and never delete media.
3. Use existing tools for consistent captures. Prefer database-native backups
   where appropriate. If writers must stop, limit interruption to affected,
   authorized services. Track and restore their prior state even on failure.

## Verify before cleanup

- Check archive integrity and expected contents. Test database health on
  isolated copies. Confirm service recovery and health. If verification fails,
  stop cleanup, preserve copies and report the failure.
- Keep the latest seven successful snapshots unless the owner specifies another
  count. Flag older copies for review. Never delete existing recovery copies.
- Present verified candidates by name for approval. A general cleanup request
  does not authorize deleting specific volumes. Only prune explicitly approved
  unused volumes with verified backups.
  Recheck all attachments immediately before each deletion. Skip changed,
  attached or uncertain volumes. Avoid blanket prune commands.
- Report protected backup locations, verified contents, service status and any
  remaining recovery or cleanup decisions without disclosing secrets.
