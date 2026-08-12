#!/usr/bin/env bash
# "Assume breach" step: strip the internet-facing NAT adapter from the
# kali/target VMs once provisioning is done, so the test network is fully
# air-gapped except for the bastion hop. Run this from the HOST, not a VM.
#
# Re-run `vagrant up --provision` (which needs the NAT adapter back) if you
# ever need to install more packages, then run this script again afterward.
set -euo pipefail

if ! command -v VBoxManage >/dev/null 2>&1; then
  echo "VBoxManage not found — is VirtualBox installed?" >&2
  exit 1
fi

for vm in zt-kali zt-target; do
  if VBoxManage list vms | grep -q "\"$vm\""; then
    echo "Powering off $vm (if running) and detaching its NAT adapter..."
    VBoxManage controlvm "$vm" poweroff 2>/dev/null || true
    sleep 2
    VBoxManage modifyvm "$vm" --nic1 none
    echo "  $vm is now air-gapped from the internet."
  else
    echo "  $vm not found (not created yet?) — skipping."
  fi
done

echo "Done. Bring VMs back up with 'vagrant up' and reach them via the bastion hop."
