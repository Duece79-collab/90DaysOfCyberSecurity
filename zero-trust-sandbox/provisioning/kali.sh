#!/usr/bin/env bash
# Kali provisioning: keep tools current, make sure Metasploit is ready,
# and run day-to-day work as a non-root user (least privilege).
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends metasploit-framework nmap

# Metasploit's local database, non-interactively.
if command -v msfdb >/dev/null 2>&1; then
  msfdb init || true
fi

# Least privilege: a dedicated non-root user for running msfconsole/tools.
if ! id operator >/dev/null 2>&1; then
  useradd -m -s /bin/bash operator
  usermod -aG sudo operator
fi

# Let 'operator' log in with the same per-machine key Vagrant already
# trusts for this box (so a direct `vagrant ssh kali` still works)...
mkdir -p /home/operator/.ssh
cp /home/vagrant/.ssh/authorized_keys /home/operator/.ssh/authorized_keys

# ...and also trust the shared "lab key" (see README) so you can hop in
# from the bastion via agent forwarding, since the bastion doesn't hold
# kali's own per-machine private key.
if [ -f /tmp/lab_key.pub ]; then
  cat /tmp/lab_key.pub >> /home/operator/.ssh/authorized_keys
  rm -f /tmp/lab_key.pub
fi

chown -R operator:operator /home/operator/.ssh
chmod 700 /home/operator/.ssh
chmod 600 /home/operator/.ssh/authorized_keys

# Root login over ssh is not needed once the operator account exists.
sed -i \
  -e 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' \
  -e 's/^#\?PermitRootLogin.*/PermitRootLogin no/' \
  /etc/ssh/sshd_config
systemctl restart ssh || true

echo "Kali ready. SSH in as 'operator' via the bastion hop, then run msfconsole."
