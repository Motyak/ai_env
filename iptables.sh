#!/bin/bash

# we will consider "docker containers" to be 172.16.x.x,
# .. so that containers outside this ip range won't be impacted

# UPDATE: have added 172.17.x.x which are separate networks..
#       ..for agents + litellm + internet proxy

set -o errexit
# set -o xtrace #debug

[ $EUID -eq 0 ] || { >&2 echo "this script must be ran with sudo"; exit 1; }

# if ran from systemd job, at startup
[ "$INVOCATION_ID" != "" ] && {
    modprobe xt_conntrack
    iptables -N DOCKER-USER 2>/dev/null || true
    iptables -C FORWARD -j DOCKER-USER 2>/dev/null || iptables -A FORWARD -j DOCKER-USER
}

iptables -F DOCKER-USER
iptables -D INPUT -s 172.16.0.0/16 -j DROP 2>/dev/null || true
iptables -D INPUT -s 172.16.0.0/16 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT 2>/dev/null || true

((REVERT)) && exit 0

# prevent containers to gate-way
iptables -I DOCKER-USER -s 172.16.0.0/16 -j DROP

# allow cloudflared to communicate with the Internet
iptables -I DOCKER-USER -s 172.16.0.101/32 ! -o br-+ -j ACCEPT

# prevent cloudflared from communicating with LAN
iptables -I DOCKER-USER -s 172.16.0.101/32 -d 192.168.1.0/24 -j DROP
# prevent proxy from communicating with LAN
iptables -I DOCKER-USER -s 172.17.0.0/24 -d 192.168.1.0/24 -j DROP

# allow containers to respond (to host and LAN machines)
iptables -I DOCKER-USER -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# prevent containers from communicating with host
iptables -I INPUT -s 172.16.0.0/16 -j DROP
# prevent proxy from communicating with host
iptables -I INPUT -s 172.17.0.0/16 -j DROP

# Allow containers to respond to connections initiated by the host
iptables -I INPUT -s 172.16.0.0/16 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
