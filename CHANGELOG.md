# Changelog

## [0.1.0] - 2026-12-24

- Added `scripts/update-media-lxcs.sh` for staged `apt-get update && apt-get -y upgrade` across CT 200, 202, 203, and 204.
- Added `--dry-run` support, per-container logs, `summary.log`, and `/var/log/lxc-updates/latest`.
- Added optional failure notification hook (`NOTIFY_CMD`, `NOTIFY_WEBHOOK_URL`, and `NOTIFY_WEBHOOK_FORMAT` for Discord, Slack, and generic webhooks).
- Added `.gitignore`, ShellCheck config, GitHub Actions lint workflow, and install/monitoring/removal docs.
