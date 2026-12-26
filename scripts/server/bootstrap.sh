#!/bin/sh
# Windows sends this committed launcher over the private SSH connection.
set -eu
revision=${1:?Missing homelab commit}
timezone=${2:?Missing host timezone}

# Serialize checkout and provisioning, including the very first deployment.
exec 9>"$HOME/.homelab-deploy.lock"
flock -n 9 || { echo 'A homelab deployment is already running.' >&2; exit 1; }
cloud-init status --wait >/dev/null || {
    echo 'Check first-boot provisioning with cloud-init status --long.' >&2
    exit 1
}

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
# MARK: Provision the server
# =============================================================================

sh scripts/server/init_system.sh "$timezone"

# Apply new group membership without requiring a second SSH login.
groups=$(id -nG)
case " $groups " in
    *" docker "*) python3 -B scripts/server/deploy.py ;;
    *) sudo -u "$(id -un)" --preserve-env=SSH_CONNECTION python3 -B scripts/server/deploy.py ;;
esac
