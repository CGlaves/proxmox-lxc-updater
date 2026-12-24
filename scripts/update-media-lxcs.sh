#!/usr/bin/env bash
set -uo pipefail

# Ordered media-stack targets: "CTID|IP|ROLE"
TARGETS=(
  "200|192.168.15.84|Plex Server"
  "202|192.168.15.86|Tautulli"
  "203|192.168.15.88|Unmanic"
  "204|192.168.15.90|Seerr"
)

LOG_ROOT="${LOG_ROOT:-/var/log/lxc-updates}"
RUN_TS="$(date '+%Y-%m-%d_%H-%M-%S')"
LOG_DIR="${LOG_ROOT}/${RUN_TS}"
SUMMARY_FILE="${LOG_DIR}/summary.log"
DRY_RUN=0

NOTIFY_ENV_FILE="${NOTIFY_ENV_FILE:-/etc/proxmox-lxc-updater/notify.env}"
if [[ -r "${NOTIFY_ENV_FILE}" ]]; then
  # shellcheck disable=SC1090
  source "${NOTIFY_ENV_FILE}"
fi

NOTIFY_CMD="${NOTIFY_CMD:-}"
NOTIFY_WEBHOOK_URL="${NOTIFY_WEBHOOK_URL:-}"
NOTIFY_WEBHOOK_FORMAT="${NOTIFY_WEBHOOK_FORMAT:-auto}"

usage() {
  cat <<'EOF'
Usage: update-media-lxcs.sh [--dry-run] [--help]

Runs a staged 'apt-get update && apt-get -y upgrade' across configured
Debian LXC containers from a Proxmox VE host shell.

Options:
  --dry-run   Simulate upgrades (apt-get -s upgrade) without modifying packages
  --help      Show this help message
EOF
}

send_failure_notification() {
  local summary_tail
  summary_tail="$(tail -n 20 "${SUMMARY_FILE}" 2>/dev/null || true)"

  if [[ -n "${NOTIFY_CMD}" ]]; then
    if [[ ! -x "${NOTIFY_CMD}" ]]; then
      echo "Warning: NOTIFY_CMD is not executable: ${NOTIFY_CMD}" >&2
    else
      RUN_TS="${RUN_TS}" \
      FAILURES="${failures}" \
      LOG_DIR="${LOG_DIR}" \
      SUMMARY_FILE="${SUMMARY_FILE}" \
      SUMMARY_TAIL="${summary_tail}" \
        "${NOTIFY_CMD}" || echo "Warning: NOTIFY_CMD failed" >&2
    fi
  fi

  if [[ -n "${NOTIFY_WEBHOOK_URL}" ]] && command -v curl >/dev/null 2>&1; then
    local host fmt payload
    host="$(hostname -f 2>/dev/null || hostname)"
    fmt="${NOTIFY_WEBHOOK_FORMAT}"

    if [[ "${fmt}" == "auto" ]]; then
      case "${NOTIFY_WEBHOOK_URL}" in
        *discord.com/api/webhooks/*|*discordapp.com/api/webhooks/*) fmt="discord" ;;
        *hooks.slack.com/services/*) fmt="slack" ;;
        *) fmt="generic" ;;
      esac
    fi

    if ! command -v python3 >/dev/null 2>&1; then
      echo "Warning: python3 required to JSON-encode webhook payload" >&2
      return 0
    fi

    payload="$(
      HOST="${host}" \
      RUN_TS="${RUN_TS}" \
      FAILURES="${failures}" \
      SUMMARY_FILE="${SUMMARY_FILE}" \
      SUMMARY_TAIL="${summary_tail}" \
      WEBHOOK_FMT="${fmt}" \
      python3 - <<'PY'
import json, os

host = os.environ["HOST"]
run_ts = os.environ["RUN_TS"]
failures = int(os.environ["FAILURES"])
summary_file = os.environ["SUMMARY_FILE"]
tail = os.environ["SUMMARY_TAIL"]
fmt = os.environ["WEBHOOK_FMT"]

tail_clipped = tail[-1200:] if len(tail) > 1200 else tail
title = f"LXC Update Failed on {host} ({failures} failure(s))"

if fmt == "discord":
    body = {
        "content": None,
        "embeds": [
            {
                "title": title,
                "color": 15158332,
                "fields": [
                    {"name": "Run", "value": f"`{run_ts}`", "inline": True},
                    {"name": "Summary", "value": f"`{summary_file}`", "inline": False},
                    {"name": "Tail", "value": f"```\n{tail_clipped}\n```", "inline": False},
                ],
            }
        ],
    }
elif fmt == "slack":
    body = {
        "text": f"*{title}*\nRun: `{run_ts}` | Summary: `{summary_file}`\n```{tail_clipped}```"
    }
else:
    body = {
        "host": host,
        "run_ts": run_ts,
        "failures": failures,
        "summary_file": summary_file,
        "summary_tail": tail_clipped,
    }

print(json.dumps(body))
PY
    )"

    curl -fsS -m 10 -X POST \
      -H 'Content-Type: application/json' \
      -d "${payload}" \
      "${NOTIFY_WEBHOOK_URL}" >/dev/null \
      || echo "Warning: webhook notification failed" >&2
  fi
}

for arg in "$@"; do
  case "${arg}" in
    --dry-run)
      DRY_RUN=1
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: ${arg}" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if ! command -v pct >/dev/null 2>&1; then
  echo "Error: 'pct' not found. Run this script on a Proxmox VE node." >&2
  exit 1
fi

mkdir -p "${LOG_DIR}"
ln -sfn "${LOG_DIR}" "${LOG_ROOT}/latest"

APT_CMD="apt-get update && apt-get -y upgrade"
if [[ "${DRY_RUN}" -eq 1 ]]; then
  APT_CMD="apt-get update && apt-get -s upgrade"
fi

{
  echo "Run started: $(date -Iseconds) | host=$(hostname -f 2>/dev/null || hostname) | dry_run=${DRY_RUN}"
} | tee -a "${SUMMARY_FILE}"

failures=0

for entry in "${TARGETS[@]}"; do
  IFS='|' read -r ctid expected_ip role <<< "${entry}"
  safe_role="${role// /-}"
  ct_log="${LOG_DIR}/ct-${ctid}-${safe_role}.log"
  start_epoch=$(date +%s)

  state="$(pct status "${ctid}" 2>/dev/null | awk '{print $2}' || true)"
  if [[ "${state}" != "running" ]]; then
    printf "%s | CT %s (%s, %s) | SKIPPED (state=%s) | 0s\n" \
      "$(date -Iseconds)" "${ctid}" "${role}" "${expected_ip}" "${state:-missing}" \
      | tee -a "${SUMMARY_FILE}"
    continue
  fi

  if pct exec "${ctid}" -- bash -c "export DEBIAN_FRONTEND=noninteractive; ${APT_CMD}" >"${ct_log}" 2>&1; then
    status="OK"
    rc=0
  else
    rc=$?
    status="FAILED(rc=${rc})"
    failures=$((failures + 1))
  fi

  elapsed=$(( $(date +%s) - start_epoch ))
  upgraded_pkgs="$(awk '/^Setting up / {print $3}' "${ct_log}" | paste -sd ', ' - || true)"

  printf "%s | CT %s (%s, %s) | %s | %ds | pkgs=%s | log=%s\n" \
    "$(date -Iseconds)" "${ctid}" "${role}" "${expected_ip}" "${status}" "${elapsed}" \
    "${upgraded_pkgs:-none}" "${ct_log}" \
    | tee -a "${SUMMARY_FILE}"
done

echo "Run finished: $(date -Iseconds) | failures=${failures} | summary=${SUMMARY_FILE}" | tee -a "${SUMMARY_FILE}"

if [[ "${failures}" -gt 0 ]]; then
  if [[ "${DRY_RUN}" -eq 0 ]]; then
    send_failure_notification
  fi
  exit 1
fi
