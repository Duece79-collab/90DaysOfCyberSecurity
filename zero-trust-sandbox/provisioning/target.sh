#!/usr/bin/env bash
# Vulnerable-target VM: installs Docker and runs official, well-known
# intentionally-vulnerable apps for Metasploit/web-app practice.
#
# For classic Metasploit *service* exploitation practice (vsftpd backdoor,
# Samba, distcc, etc.) download Metasploitable2 yourself from Rapid7's
# official listing and attach the VMDK as an extra disk on this VM — avoid
# unofficial third-party Vagrant boxes for it.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl gnupg

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# OWASP Juice Shop — official image, actively maintained.
docker run -d --name juice-shop --restart unless-stopped -p 3000:3000 bkimminich/juice-shop

# DVWA — official image from the project's own maintainer.
docker run -d --name dvwa --restart unless-stopped -p 80:80 ghcr.io/digininja/dvwa:latest

echo "Target ready: Juice Shop on :3000, DVWA on :80 (reachable only from the isolated test network)."
