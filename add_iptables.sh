#!/bin/bash
set -o errexit
#set -o xtrace #debug

[ $EUID -eq 0 ] || { >&2 echo "this script must be ran with sudo"; exit 1; }

SCRIPT_DIR="$(realpath "$(dirname "$0")")"
SYSTEMD_FILE="$SCRIPT_DIR/docker-firewall.service"
export IPTABLES_SCRIPT="$SCRIPT_DIR/iptables.sh"
envsubst < "$SYSTEMD_FILE" > /etc/systemd/system/docker-firewall.service

systemctl daemon-reload
systemctl enable docker-firewall.service
systemctl restart docker-firewall.service
systemctl status docker-firewall.service
