# Removal

1. Remove the symlink and installed script:

   ```bash
   rm -f /root/upgrade_lxcs /usr/local/bin/update-media-lxcs.sh
   ```

2. Remove any cron entry if you added one (`crontab -e`).

3. Optionally remove notification config and stored logs (only after confirming you no longer need them):

   ```bash
   rm -rf /etc/proxmox-lxc-updater /var/log/lxc-updates
   ```
