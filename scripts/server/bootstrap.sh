#!/bin/sh
# The deploying computer sends this committed launcher over the private SSH connection.
set -eu
action=${1:?Missing homelab command}
revision=${2:?Missing homelab commit}

# =============================================================================
# MARK: Verify the setup connection
# =============================================================================

if [ "$action" = setup ]; then
    # The installer, SSH alias and Samba shares use the same Ubuntu login.
    # shellcheck source=/dev/null
    . /etc/os-release
    if [ "$ID" != ubuntu ] || [ "$(id -un)" != homelab ]; then
        echo 'Use homelab setup with the homelab login on Ubuntu Server.' >&2
        exit 1
    fi

    # The firewall must keep this SSH connection reachable after setup.
    case "${SSH_CONNECTION:-}" in
        "192.168.247.1 "*" 192.168.247.2 22") ;;
        *) echo 'Run setup over the private VM management link.' >&2; exit 1 ;;
    esac
    addresses=$(ip -o -4 address show dev management)
    printf '%s\n' "$addresses" | grep -Eq ' inet 192\.168\.247\.2/30( |$)' || {
        echo 'Expected 192.168.247.2/30 on the management adapter.' >&2
        exit 1
    }

    # A fresh installation can accept SSH before first-boot provisioning finishes.
    cloud-init status --wait >/dev/null || {
        echo 'Check first-boot provisioning with cloud-init status --long.' >&2
        exit 1
    }
fi

# =============================================================================
# MARK: Update the dedicated server checkout
# =============================================================================

# Serialize checkout and provisioning, including the very first deployment.
exec 9>"$HOME/.homelab-deploy.lock"
flock -n 9 || { echo 'Homelab setup or deployment is already running.' >&2; exit 1; }

repository=https://github.com/mohdfareed/homelab.git
checkout="$HOME/homelab"
if [ ! -e "$checkout" ]; then
    git init --quiet "$checkout"
    git -C "$checkout" remote add origin "$repository"
fi

# Never adopt another checkout, overwrite local edits or load stray .env files.
cd "$checkout"
if [ -L "$checkout" ] || [ ! -d .git ] || [ "$(git remote get-url origin)" != "$repository" ]; then
    echo 'Expected a dedicated homelab checkout in ~/homelab.' >&2
    exit 1
fi
changes=$(git status --porcelain --ignored)
if [ -n "$changes" ]; then
    echo 'Review local changes in ~/homelab with git status --ignored.' >&2
    exit 1
fi

# Fetch only the selected commit. Never fall back to the branch tip.
if ! GIT_TERMINAL_PROMPT=0 git fetch --no-tags --depth=1 origin "$revision"; then
    echo "Cannot fetch $revision. Check GitHub access and push the homelab commit." >&2
    exit 1
fi
git checkout --detach --no-overwrite-ignore "$revision"

# =============================================================================
# MARK: Run the requested command
# =============================================================================

case "$action" in
    setup)
        sh scripts/server/init_system.sh "${3:?Missing host timezone}"
        sh scripts/server/init_storage.sh
        sh scripts/server/init_docker.sh
        sh scripts/server/init_firewall.sh
        sh scripts/server/init_samba.sh
        echo 'Server ready. Run homelab deploy.'
        ;;
    deploy)
        # A new SSH session picks up Docker group membership from setup.
        if ! systemctl is-active --quiet homelab-firewall.service ||
            ! docker network inspect homelab >/dev/null 2>&1; then
            echo 'Check the firewall and Docker. Run homelab setup on the VM host.' >&2
            exit 1
        fi
        python3 -B scripts/server/deploy.py
        ;;
    *) echo 'Expected setup or deploy.' >&2; exit 1 ;;
esac
