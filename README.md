# Proxmox LXC Media Updater

[![ShellCheck](https://github.com/CGlaves/proxmox-lxc-updater/blob/main/.github/workflows/lint.yml/badge.svg?branch=main)](hhttps://github.com/CGlaves/proxmox-lxc-updater/blob/main/.github/workflows/lint.yml)

A lightweight, staged Bash updater run as `root` on a **Proxmox VE** host shell to update Debian LXC containers in dependency order using `pct exec`.

## Default Target Stack

| CTID | IP Address | Role | Order |
| :--- | :--- | :--- | :--- |
| `200` | `192.168.15.84` | Plex Server | 1 |
| `202` | `192.168.15.86` | Tautulli | 2 |
| `203` | `192.168.15.88` | Unmanic | 3 |
| `204` | `192.168.15.90` | Seerr | 4 |

## Why This Design

- **Staged order:** Updates Plex before dependent monitoring, transcoding, and request containers.
- **Routine safety:** Uses `apt-get upgrade` by default rather than `dist-upgrade` / `full-upgrade`, avoiding unexpected package removals during automated runs.
- **Auditability:** Writes per-container APT logs and a `summary.log` under `/var/log/lxc-updates/<timestamp>/`, plus a `latest` symlink.
- **Host-side execution:** Uses `pct exec`, so SSH does not need to be enabled inside every container.
- **Optional failure alerts:** Supports `NOTIFY_CMD` and JSON webhooks (`auto`, `discord`, `slack`, `generic`) via `/etc/proxmox-lxc-updater/notify.env`.

## Quick Start

```bash
git clone https://github.com/CGlaves/proxmox-lxc-updater.git
cd proxmox-lxc-updater
install -m 0755 scripts/update-media-lxcs.sh /usr/local/bin/update-media-lxcs.sh
ln -sf /usr/local/bin/update-media-lxcs.sh /root/upgrade_lxcs

cd /root
./upgrade_lxcs --dry-run
./upgrade_lxcs
```

## Documentation

- [Installation Guide](docs/INSTALL.md)
- [Monitoring & Troubleshooting](docs/MONITORING.md)
- [Removal & Rollback](docs/REMOVAL.md)
- [Changelog](CHANGELOG.md)

## Local Linting

```bash
bash -n scripts/update-media-lxcs.sh
shellcheck --severity=warning --shell=bash scripts/update-media-lxcs.sh
```

## Notes & Limitations

- Assumes **Debian/Ubuntu** containers with `bash` and `apt-get`.
- LXC containers share the Proxmox host kernel; host kernel updates must still be rolled out node-by-node.
- For major Debian/Proxmox releases or held-back dependency conflicts, preview changes first (`apt-get -s dist-upgrade` or `apt-get -s full-upgrade`) rather than automating blindly.
