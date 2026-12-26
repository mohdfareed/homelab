---
name: homelab-deployment
description: Plan, apply or verify homelab VM provisioning on Windows, Ubuntu setup or a Compose deployment.
---

# Deploy the homelab

## Review locally

Review the launcher and affected server files. In a Machine checkout,
compare the submodule's HEAD and pending changes with the parent pointer.
Summarize which services, data and access paths can change. Use `README.md`
for provisioning and `docker/README.md` for routes and secrets.

**Wait for owner review of the changes and explicit deployment approval
before SSH or any live action.** Publishing a commit needs its own authorization.

## Choose the operation

Use `mc show home` to identify the active checkout. For setup and deploy,
verify the selected homelab commit is available on GitHub. The launcher
refuses staged, modified or untracked files in `config/`, `docker/` or
`scripts/server/`. Ubuntu also rejects ignored files in `~/homelab`.
Preserve changes on both hosts.

- **Management tools.** A filtered `mc deploy homelab` includes the shell
  prerequisite and SSH override. It skips the machine's VM and power scripts.
- **Host provisioning.** Follow Machine's `config/machines/homelab/README.md`.
  A full `mc deploy -m homelab` can enable Hyper-V and start a new VM.
  Keep the data HDD detached during installation.
  Verify the SSH fingerprint at the VM console before trusting the connection.
- **Server setup.** On the VM host, verify `mc show id` returns `homelab`.
  Run `homelab setup` for Ubuntu prerequisites, storage, firewall or shares.
  Confirm the filesystem UUID before assigning storage. Keep console access
  until a fresh `homelab ssh` session works after firewall changes.
- **Service update.** Check storage and the active firewall, then use
  `homelab deploy` on Windows or macOS. Keep remote clients on the VM host's
  jump route so replacing the gateway cannot interrupt deployment. The command
  updates every project. If approval covers one service, don't run it.

## Verify the outcome

- After setup or deploy, compare `git -C ~/homelab rev-parse HEAD` on Ubuntu
  with the selected commit. Get separate approval for disruptive reboot
  or missing-disk tests.
- After a service update, check `homelab status` even on failure. Projects
  update sequentially, so earlier ones may have changed. The command lists
  containers. Verify running image IDs, mounts, health and private routes
  separately before retrying or reporting success.
