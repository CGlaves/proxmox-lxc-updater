# Installation

## Prerequisites

- Root shell access on a Proxmox VE node.
- Target containers `200`, `202`, `203`, and `204` running Debian/Ubuntu with `bash` available.
- Recent Proxmox backups or snapshots before your first run.

## Steps

1. Copy the script to `/usr/local/bin`:

   ```bash
   install -m 0755 scripts/update-media-lxcs.sh /usr/local/bin/update-media-lxcs.sh
   ```

2. Create the convenience symlink in `/root`:

   ```bash
   ln -sf /usr/local/bin/update-media-lxcs.sh /root/upgrade_lxcs
   ```

3. Verify container IDs and running states:

   ```bash
   pct list | awk 'NR==1 || $1 ~ /^(200|202|203|204)$/'
   ```

4. Run a simulation first:

   ```bash
   cd /root && ./upgrade_lxcs --dry-run
   ```

## Optional Failure Notifications

Create `/etc/proxmox-lxc-updater/notify.env` (mode `0600`) to configure `NOTIFY_CMD`, `NOTIFY_WEBHOOK_URL`, and `NOTIFY_WEBHOOK_FORMAT` (`auto`, `discord`, `slack`, or `generic`). Notifications are only sent on non-dry-run failures.

## Optional Weekly Cron Job

```cron
0 4 * * 0 /usr/local/bin/update-media-lxcs.sh >/dev/null 2>&1
```
