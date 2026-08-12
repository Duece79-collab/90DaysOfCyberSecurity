#!/usr/bin/env bash
# Bastion / jump host hardening: default-deny firewall, ssh hardening,
# brute-force protection. This is the only box meant to be reachable from
# the host; everything else in the lab is reached by hopping through here.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ufw fail2ban rsyslog

# --- Default-deny firewall -------------------------------------------------
# Rules are written by IP/subnet rather than interface name, since guest OS
# interface naming (eth0 vs enp0sX) isn't guaranteed across box images.
ufw --force reset
ufw default deny incoming
ufw default deny outgoing
ufw allow in on lo
ufw allow out on lo

# SSH in: `vagrant ssh` reaches this box over its NAT port-forward (which is
# only exposed on the host's own loopback, not your LAN), and the
# 10.10.10.0/24 management network is available too if you connect directly.
ufw allow 22/tcp comment 'ssh in'

# Outbound is otherwise fully denied except the hop into the isolated test
# network — this is the box's only path to kali/target.
ufw allow out to 10.20.20.0/24 comment 'hop to test-net'

ufw --force enable

# --- SSH hardening ----------------------------------------------------------
sed -i \
  -e 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' \
  -e 's/^#\?PermitRootLogin.*/PermitRootLogin no/' \
  -e 's/^#\?X11Forwarding.*/X11Forwarding no/' \
  /etc/ssh/sshd_config
systemctl restart ssh

# --- Brute-force protection --------------------------------------------------
systemctl enable --now fail2ban

# --- Centralized logging (point kali/target syslog here if desired) --------
sed -i 's/^#module(load="imudp")/module(load="imudp")/' /etc/rsyslog.conf || true
systemctl enable --now rsyslog

echo "Bastion hardened: default-deny firewall, key-only ssh, fail2ban active."
