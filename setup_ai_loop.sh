#!/bin/bash
set -o errexit
# set -o xtrace #debug

[ $EUID -eq 0 ] || { >&2 echo "this script must be ran with sudo"; exit 1; }

cd "$(dirname "$(readlink -f "$0")")"

if [ ! -e ai_bare_repos.img ]; then
    # create sparse image and format it
    truncate -s 500M ai_bare_repos.img
    mkfs.ext4 -F -m 0 ai_bare_repos.img
    chown 1000:1000 ai_bare_repos.img
    chmod 600 ai_bare_repos.img
fi
export IMG_PATH=$(realpath ai_bare_repos.img)

# create mount point
export MOUNT_PATH="$(getent passwd 1000 | cut -d: -f6)/.local/share/ai_bare_repos"
sudo -u "#1000" mkdir -p "$MOUNT_PATH"
chown 1000:1000 $MOUNT_PATH/
chmod 700 $MOUNT_PATH/

envsubst < mount-ai-loop.service > /etc/systemd/system/mount-ai-loop.service
cp ai-agents.slice /etc/systemd/system/

systemctl daemon-reload
systemctl enable mount-ai-loop.service
systemctl restart mount-ai-loop.service

systemctl status mount-ai-loop.service --no-pager
systemctl status ai-agents.slice --no-pager || true
