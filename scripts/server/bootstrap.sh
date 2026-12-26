#!/bin/sh
# Windows sends this committed launcher over the private SSH connection.
set -eu
action=${1:?Missing homelab command}
revision=${2:?Missing homelab commit}

# Serialize checkout and provisioning, including the very first deployment.
exec 9>"$HOME/.homelab-deploy.lock"
flock -n 9 || { echo 'Homelab setup or deployment is already running.' >&2; exit 1; }

# A fresh installation can accept SSH before first-boot provisioning finishes.
if [ "$action" = setup ]; then
    cloud-init status --wait >/dev/null || {
        echo 'Check first-boot provisioning with cloud-init status --long.' >&2
        exit 1
    }
fi

# =============================================================================
# MARK: Update the dedicated server checkout
# =============================================================================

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
        echo 'Server ready. Run homelab deploy from Windows.'
        ;;
    deploy)
        # A new SSH session picks up Docker group membership from setup.
        if ! systemctl is-active --quiet homelab-firewall.service ||
            ! docker network inspect homelab >/dev/null 2>&1; then
            echo 'Check the firewall and Docker. Run homelab setup before deploying.' >&2
            exit 1
        fi
        python3 -B scripts/server/deploy.py
        ;;
    *) echo 'Expected setup or deploy.' >&2; exit 1 ;;
esac
