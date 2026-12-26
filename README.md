# Homelab

Select the `homelab` module on any Windows or macOS machine that needs
the PowerShell command and SSH access. Only the
[host machine](https://github.com/mohdfareed/machine/tree/main/config/machines/homelab)
supplies the VM and power scripts and a direct SSH route to Ubuntu.

| Command                | Run on         | Effect                                                        |
| ---------------------- | -------------- | ------------------------------------------------------------- |
| `mc deploy homelab`    | Host or client | Install the command, SSH settings and shell prerequisites     |
| `mc deploy -m homelab` | Windows host   | Apply the full host setup, including VM and power settings    |
| `homelab setup`        | VM host        | Configure Ubuntu, storage, firewall and shares                |
| `homelab deploy`       | Host or client | Update all Docker services on Ubuntu                          |

For new installations, use the [latest Ubuntu Server LTS](https://ubuntu.com/download/server).
Use the sudo-capable `homelab` SSH login over the private management link. Complete
[secrets and routing setup](docker/README.md) before the first deployment.

## Windows host

### Server VM

1. Run `mc deploy -m homelab`. If it enabled Hyper-V, reboot and repeat the command.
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

If creation fails before the first boot, inspect `homelab-server-setup` in
Hyper-V Manager. Preserve any data and move aside incomplete installation
files before retrying. Setup refuses to reuse a partial VM or overwrite disks.

Windows starts the VM at boot and requests a guest shutdown when it shuts
down. Host deployment also disables automatic checkpoints. For an existing
VM, it updates those policies while preserving the current power state,
disks, adapters and installed keys.

### Management link

Setup keeps the Default Switch for internet access and creates an internal
`homelab-management` switch. Windows uses `192.168.247.1`. The
[installer configuration](config/cloud-init/user-data) assigns `192.168.247.2`
to the Ubuntu adapter named `management` and enables key-only SSH.

1. In the installed VM's console, run
   `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`.
2. In a fresh Windows PowerShell 7 session, run `homelab ssh`. Accept the
   host key only if the SHA256 fingerprint matches the console.
3. Exit the SSH session. On the host, `homelab-server-local` connects
   directly to Ubuntu even when Docker or Tailscale is down.

### Storage HDD

In Windows Disk Management, take the storage HDD offline. In Hyper-V Manager,
open the VM's settings and attach the physical disk to its SCSI controller. **Never mount it writable on both systems.**

## Storage and startup

- Prepare an ext4 or XFS filesystem before setup. Setup never formats disks.
- Keep application data on the server SSD in `~/.homelab`.
- Docker and Samba depend on the `/srv/storage` mount. If the disk is missing,
  Ubuntu can still boot and accept SSH over the management link.

| Path under `/srv/storage`       | Purpose                                                                  |
| ------------------------------- | ------------------------------------------------------------------------ |
| `Drive/`                        | Personal file share at `smb://files/Drive`                               |
| `Media/`                        | Docker apps share `movies`, `series`, `anime` and `downloads` at `/data` |
| `Backups/TimeMachine/`          | Shared destination with one sparsebundle per Mac                         |
| `Backups/Homelab/`              | Local Restic repository for application state                            |

### Set up the server

1. Review [smb.conf](config/smb.conf) and the [gateway network](docker/README.md).
   Push the selected **homelab** commit to GitHub so the VM can fetch it.
   You can use a feature branch.
2. Run `homelab setup` on the VM host with the `homelab` machine selected.
   Have these ready.
   - The Ubuntu sudo password.
   - The storage **filesystem UUID** from the disk list shown at the prompt.
     Setup saves it in `/etc/fstab` with `nofail`.
   - One SMB password for both shares. Review the prompt to preserve the
     default Samba configuration as `smb.conf.original` and replace it.
3. Test a new `homelab ssh` connection after the firewall is installed.

Run setup again for changes to storage, firewall rules, Samba or the server
timezone. To override the host timezone, set `MC_HOMELAB_TIMEZONE` to
an IANA name such as `America/New_York` before setup.

- Check `cloud-init status --long` if first-boot provisioning fails.
- Setup adds the Ubuntu login to the `docker` group, which grants
  [root-level access](https://docs.docker.com/engine/install/linux-postinstall/).
- Changes to `config/cloud-init/` apply when creating a VM.

### Manage from another Windows PC or Mac

The [client SSH configuration](ssh/homelab-server-local) uses `homelab` as
a jump host to reach Ubuntu over the private link. The client authenticates
to both hosts. No Windows desktop session or running gateway container is needed.

1. Connect to Tailscale. In PowerShell 7, run `mc deploy homelab` on the
   selected client. For example, use `mc deploy homelab -m macbook` on the MacBook.
2. If the Windows host login differs from your client login, set it in
   `~/.ssh/config.d/homelab`, replacing `WINDOWS_USER`.

   ```sshconfig
   Host homelab
       User WINDOWS_USER
   ```

3. Run `homelab status`. Verify the Windows and Ubuntu host fingerprints
   against their consoles on first connection. The client needs an authorized
   SSH key for each host.

### Deploy

1. Run `homelab deploy` from the host or a configured client.
   It checks storage and each project's secrets before starting containers.
   - Enter the 1Password service-account token on first use. If validation
     fails, you can retry with another token or keep the saved one.
   - Supply a [Plex claim](docker/media/README.md) if prompted for a new server.
2. Run `homelab status`. Check that Tailscale lists `homelab-server` as an
   approved host for each Service.

Deploy pulls published images and rebuilds local images for every project.
It uses the pushed homelab commit checked out on the computer running
`homelab deploy`. Use `mc sync` there first if you need newer configuration
from Machine. Keep `~/homelab/` on Ubuntu clean.

If deployment fails, run `homelab status` before retrying. Earlier projects
may already have updated.

## File shares

Use the Ubuntu username `homelab` and its separate SMB password for both
shares. Change that password with `sudo smbpasswd homelab`.

- Connect to `smb://files/Drive` in Finder for personal files.
- On each trusted Mac, connect to `smb://files/TimeMachine` and select it
  in Time Machine settings. Enable encryption on each Mac and save its
  backup password. Each Mac maintains its own sparsebundle.

Keep the login private. It can modify Drive and delete any backup bundle,
even an encrypted one.

## Dashboard

Homepage shows the server filesystem under **Server** and the HDD under
**Mass Storage**. Leave `/srv/storage/.capacity` empty. This read-only mount
provides capacity without sharing your files with Homepage.

Run `homelab storage` for a live breakdown of Media, Drive, Time Machine,
homelab backups and other usage.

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
- Back up application databases and settings while their writers are stopped.
- Skip replaceable media, transcode caches, downloads and reproducible images.
- Keep credentials and backup passwords outside Git.
- If SSH is unavailable, use the server console and check the storage mount
  before restarting Docker. Never create a substitute library on the boot disk.
