# Monitoring & Troubleshooting

## Log Layout

Each run creates `/var/log/lxc-updates/<YYYY-MM-DD_HH-MM-SS>/` and updates `/var/log/lxc-updates/latest`:

- `summary.log` — One line per container with status, elapsed time, upgraded package names, and log path.
- `ct-<CTID>-<Role>.log` — Full `apt-get` output for that container.

## Useful Commands

```bash
# View latest run summary
cat /var/log/lxc-updates/latest/summary.log

# Inspect package unpack/setup lines for Plex
grep -E '^(Unpacking |Setting up )' /var/log/lxc-updates/latest/ct-200-Plex-Server.log

# Check for failed containers across recent runs
grep -rn 'FAILED' /var/log/lxc-updates/*/summary.log

# Prune logs older than 30 days
find /var/log/lxc-updates -mindepth 1 -maxdepth 1 -type d -mtime +30 -exec rm -rf {} +
```

## Exit Codes

- `0` — All running target containers updated cleanly (or were skipped cleanly).
- `1` — One or more containers returned a non-zero `apt-get` exit code.
- `2` — Invalid CLI flag.
