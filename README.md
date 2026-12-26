# Homelab

For new installations, use the [latest Ubuntu Server LTS](https://ubuntu.com/download/server).
Use a sudo-capable SSH login over the private management link. Complete
[secrets and routing setup](docker/README.md) before the first deployment.

## Windows

### Server VM

1. If setup enabled Hyper-V, reboot and repeat your machine deployment.
   With Hyper-V running, deployment creates `C:\VMs`, downloads the latest
   Ubuntu Server LTS ISO for the host (amd64 or arm64), verifies its SHA256
   checksum and starts the VM.
2. In Hyper-V Manager, connect to `homelab-server`. Confirm the 100 GB
   virtual disk and keep the prefilled hostname and username (`homelab`).
   Choose a password for console login and sudo.
3. When installation finishes, eject the Ubuntu and CIDATA discs. Boot from
   the virtual disk before attaching the storage HDD.

Optional overrides before creating the VM

- `HOMELAB_VM_DIR` changes the VM directory.
- `HOMELAB_UBUNTU_ARCH` overrides image detection (`amd64` or `arm64`).
  The image must match the host CPU architecture.
- `HOMELAB_UBUNTU_ISO` selects a trusted local ISO and skips verification.

If setup fails before the first boot, repeat the deployment to resume the
offline `homelab-server-setup` VM. Setup checks that the only attached disk
is the expected system disk. It renames the VM to `homelab-server` after startup.

Windows starts the VM at boot and requests a guest shutdown when it shuts
down. Subsequent deployments update the startup policy only. They preserve
the VM's power state, disks, adapters and installed keys.

### Management link

Setup keeps the Default Switch for internet access and creates an internal
`homelab-management` switch. Windows uses `192.168.247.1`. The
[installer configuration](config/cloud-init/user-data) assigns `192.168.247.2`
to the Ubuntu adapter named `management` and enables key-only SSH.

1. In the installed VM's console, run
   `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`.
2. In a fresh Windows PowerShell 7 session, run `homelab ssh`. Accept the
   host key only if the SHA256 fingerprint matches the console.
3. Exit the SSH session. The [local alias](ssh/homelab-server-local) works
   independently of Docker and Tailscale.

### Storage HDD

Take the prepared storage HDD offline in Windows and attach it to the VM's
SCSI controller. **Never mount it writable on both systems.**

## Storage and startup

- Attach the prepared storage disk. Deployment accepts an existing ext4 or
  XFS filesystem. It never formats disks or transfers data.
- Keep application data on the server SSD in `~/.homelab`.
- Docker and Samba depend on the `/srv/storage` mount. If the disk is missing,
  Ubuntu can still boot and accept SSH over the management link.

| Path under `/srv/storage`       | Purpose                                                                  |
| ------------------------------- | ------------------------------------------------------------------------ |
| `Drive/`                        | Personal file share at `smb://files/Drive`                               |
| `Media/`                        | Docker apps share `movies`, `series`, `anime` and `downloads` at `/data` |
| `Backups/TimeMachine/<device>/` | Separate private share per Mac                                           |
| `Backups/Homelab/`              | Local Restic repository for application state                            |

### Deploy

1. Review [smb.conf](config/smb.conf) and the [gateway network](docker/README.md).
   Commit and push changes to the **homelab** repository. A pushed feature
   branch is fine. The parent machine repository can be updated separately.
2. Run `homelab deploy` on Windows. On first use, have these ready.
   - Your sudo password and 1Password service-account token.
   - The storage **filesystem UUID** from the disk list shown at the prompt.
     Deployment saves it in `/etc/fstab` with `nofail` and checks it on later runs.
   - A separate SMB password for each declared share. Review the prompt to
     save the existing Samba configuration as `smb.conf.original` and replace it.
   - A [Plex claim](docker/media/README.md) when prompted for a new server.
3. Run `homelab status`. Check that Tailscale lists `homelab-server` as an
   approved host for each Service. Test a new `homelab ssh` connection.

`homelab deploy` syncs the server and media schedules to the host timezone.
To use a different timezone, set `MC_HOMELAB_TIMEZONE` on the host to an
IANA name such as `America/New_York` before deployment.

- Ubuntu installs Git. On first boot, cloud-init configures the stable
  1Password repository, installs the CLI, Restic and nftables, and creates
  the Docker group. Check `cloud-init status --long` if provisioning fails.
- Windows sends the local homelab commit ID. Ubuntu fetches that revision
  from GitHub over HTTPS and checks it out in `~/homelab/`. Keep that directory
  clean. The server needs GitHub access on each deploy.
- Deployment checks each project's secrets before starting services. It
  installs Docker Engine, Compose, Buildx and Samba after their prerequisites.

The login joins the `docker` group, which grants
[root-level access](https://docs.docker.com/engine/install/linux-postinstall/).
Setup creates missing directories and checks existing permissions without
recursively changing ownership.

Changes to `config/cloud-init/` apply when creating a VM. For an existing VM,
apply prerequisite changes through the server setup scripts.
If a deployment fails, the checkout may be newer than the running services.
Check `homelab status` before retrying.

## File shares

- Connect in Finder to `smb://files/Drive` with `driveuser`. Use
  `smb://files/TimeMachine-MacBook` with `macbookbackup` for Time Machine.
  Verify the Drive account cannot open the backup share.
- For another Mac, copy the `[TimeMachine-MacBook]` section in [smb.conf](config/smb.conf).
  Change the device name in the heading and path, then choose a unique account
  in `valid users`. Commit, push and run `homelab deploy`.
  Each share gets a private directory and a dedicated non-login account.
  Set filesystem quotas separately if you need hard limits.
- Change a password with `sudo smbpasswd <user>`. Removing a declaration stops
  sharing that folder on the next deployment. It preserves the account and files.

## Dashboard

Homepage shows the server filesystem under **Server** and the HDD under
**Mass Storage**. Leave `/srv/storage/.capacity` empty. This read-only mount
provides capacity without sharing your files with Homepage.

Run `homelab storage` for a live breakdown of Media, Drive, Time Machine,
homelab backups and other usage. Only this command scans the folders.

## App backups

- Store the Restic password in a root-only file at
  `/root/restic-password` and keep a separate recovery copy.
- Verify the HDD mount with `python3 ~/homelab/scripts/server/storage.py`. For a **new** repository
  only, run `sudo restic -r /srv/storage/Backups/Homelab --password-file /root/restic-password init`.
- Run `homelab backup` when a brief interruption is acceptable. It stops
  running containers that write to `~/.homelab` without a confirmation prompt.
- Restic snapshots that directory except Plex cache and logs. The command
  attempts to restart those containers even if the snapshot fails. After a
  successful backup it checks repository metadata and keeps all snapshots.
  Media, Drive, Time Machine and Docker volumes including gateway identity
  are outside this backup. Test a restore before relying on it.

## Recovery

- Keep irreplaceable files in the cloud and an independent local backup.
- Back up consistent application databases, settings and watchlist state locally.
- Skip replaceable media, transcode caches, downloads and reproducible images.
- Keep credentials and backup passwords outside Git.
- If SSH is unavailable, use the server console and check the storage mount
  before restarting Docker. Never create a substitute library on the boot disk.
