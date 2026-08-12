# Zero-Trust Kali/Metasploit Sandbox

A local, disposable lab for practicing with Kali Linux and Metasploit against
**your own intentionally-vulnerable targets**, built around zero-trust
principles instead of a flat "everything on one NAT network" setup.

> **Rules of engagement**
> Only ever point Kali/Metasploit at machines *in this lab* that you deployed
> yourself (DVWA, Juice Shop, Metasploitable2, HTB/Vulnhub images you
> downloaded, etc.). Never run scans or exploits against systems you don't
> own or don't have explicit written authorization to test. This lab is
> designed so the test segment has **no route to the internet or your real
> LAN**, precisely so mistakes stay contained.

## Zero-trust design principles applied here

| Principle | How it's implemented |
|---|---|
| Never trust, always verify | Access to the lab goes through a **bastion/jump host**; nothing is reachable directly from your everyday host |
| Least privilege | Kali runs commands as a non-root `operator` user; bastion has a locked-down `sudo` policy |
| Micro-segmentation | Two separate virtual networks: a **management network** (you ↔ bastion) and an **isolated test network** (bastion/Kali ↔ target) |
| Default deny | The bastion's firewall (`ufw`) denies all inbound/outbound by default and only allows explicitly listed rules |
| Assume breach | Test-network VMs have **no internet egress** (removable NAT adapter) and are snapshotted so you can instantly roll back after any exercise |
| Continuous monitoring | Bastion runs `rsyslog` + `fail2ban`; you can point Kali/target syslog at it |
| Encrypt at rest | Store the VirtualBox VM folder on an encrypted volume (LUKS/FileVault/BitLocker) — see notes below |

## Architecture

```mermaid
flowchart LR
    subgraph Host["Your physical host"]
        You(("You"))
    end

    subgraph MgmtNet["Management network (host-only, 10.10.10.0/24)"]
        Bastion["Bastion / jump host\n10.10.10.10"]
    end

    subgraph TestNet["Isolated test network (internal-only, no internet, 10.20.20.0/24)"]
        Kali["Kali + Metasploit\n10.20.20.20"]
        Target["Vulnerable target(s)\nDVWA / Juice Shop / Metasploitable2\n10.20.20.30"]
    end

    You -- "SSH key auth" --> Bastion
    Bastion -- "explicit allow-listed hop" --> Kali
    Kali -- "attacks (in-lab only)" --> Target
```

You never SSH straight into Kali. You SSH into the bastion, then hop from the
bastion into Kali — the same "verify explicitly at every hop" pattern a real
zero-trust network uses, just scaled down to two hosts.

## Option A — Full VM lab (Vagrant + VirtualBox)

This gives you real network isolation using separate virtual networks, which
is the more faithful zero-trust demo.

### Prerequisites
- [VirtualBox](https://www.virtualbox.org/)
- [Vagrant](https://developer.hashicorp.com/vagrant/install)

### Generate the lab key

The bastion reaches Kali by forwarding your host's ssh-agent — it doesn't
store a private key itself. Generate a dedicated keypair for this lab
(`.gitignore` already excludes both files so it never gets committed):

```bash
cd zero-trust-sandbox
ssh-keygen -t ed25519 -f lab_key -N ""
```

### Bring it up

```bash
vagrant up bastion kali
```

The `target` VM is defined but not auto-started (`autostart: false`) — start
it explicitly once you've decided what vulnerable app to run on it:

```bash
vagrant up target
```

`provisioning/target.sh` installs Docker and runs official, well-known
vulnerable-app images (OWASP Juice Shop, DVWA) for Metasploit/web-app
practice. For classic Metasploit service-exploitation practice (vsftpd
backdoor, Samba, etc.), download **Metasploitable2** directly from Rapid7's
official listing and import the VMDK as an extra disk on the `target` VM —
don't use random third-party Vagrant boxes for it (supply-chain risk).

### Access the lab (bastion → Kali hop)

```bash
eval "$(ssh-agent)"
ssh-add lab_key
vagrant ssh bastion -- -A
# from inside the bastion (agent forwarding lets this authenticate with lab_key):
ssh operator@10.20.20.20    # hops onto Kali over the isolated test network
```

### Lock down internet egress (the "assume breach" step)

Once `vagrant up kali` / `vagrant up target` have finished installing
packages, remove their NAT (internet) adapter so the test network is fully
air-gapped except for the bastion hop:

```bash
./scripts/lockdown-network.sh
```

Re-run `vagrant up --provision` (which briefly needs internet again) any
time you need to install more packages, then lock it down again afterward.

### Snapshot / revert between exercises

```bash
vagrant snapshot save kali clean
vagrant snapshot save target clean
# ... do your testing ...
vagrant snapshot restore kali clean
vagrant snapshot restore target clean
```

### Tear down

```bash
vagrant destroy -f
```

## Option B — Lightweight lab (Docker Compose)

Faster to start, good for web-app-focused Metasploit modules (DVWA, Juice
Shop). Less isolation than Option A since it's containers rather than full
VMs, but the Docker network is still `internal: true` (no route out, and not
published to your host either — you must `exec` in explicitly).

### Prerequisites
- Docker + Docker Compose plugin

### Bring it up

```bash
cd zero-trust-sandbox/docker
docker compose up -d --build
docker compose exec kali bash
```

Inside the Kali container:

```bash
msfconsole
# targets are reachable at 10.20.20.30 (DVWA) and 10.20.20.31 (Juice Shop)
```

### Tear down

```bash
docker compose down -v
```

## Encrypting the lab at rest

VM disks and Docker volumes will contain exploit artifacts, loot, and
credentials from your exercises. Keep the parent directory on an encrypted
volume:
- Linux: LUKS-encrypted partition/home directory
- macOS: FileVault
- Windows: BitLocker

## Files in this lab

```
zero-trust-sandbox/
├── README.md                    # this file
├── Vagrantfile                  # bastion + kali + target VM definitions
├── provisioning/
│   ├── bastion.sh                # default-deny firewall, fail2ban, ssh hardening
│   ├── kali.sh                   # metasploit setup, low-priv operator user
│   └── target.sh                 # Docker + official vulnerable-app containers
├── scripts/
│   └── lockdown-network.sh       # strips internet NIC from kali/target VMs
└── docker/
    ├── docker-compose.yml        # internal-only network, kali + DVWA + Juice Shop
    └── Dockerfile.kali           # official kalilinux/kali-rolling + metasploit-framework
```
