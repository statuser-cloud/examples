#!/usr/bin/env bash
set -Eeuo pipefail

# Generic heartbeat wrapper for cron jobs and scheduled scripts.
# Usage:
#   STATUSER_HEARTBEAT_URL="https://hb.statuser.cloud/<token>" heartbeat-wrapper.sh -- /path/to/job.sh
# or:
#   STATUSER_HEARTBEAT_TOKEN="<token>" heartbeat-wrapper.sh -- /path/to/job.sh

usage() {
  printf 'Usage: %s [--] <command> [args...]\n' "$0" >&2
  exit 2
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
fi

if [[ "${1:-}" == "--" ]]; then
  shift
fi

if [[ "$#" -eq 0 ]]; then
  usage
fi

if [[ -n "${STATUSER_HEARTBEAT_URL:-}" ]]; then
  HEARTBEAT_URL="${STATUSER_HEARTBEAT_URL%/}"
elif [[ -n "${STATUSER_HEARTBEAT_TOKEN:-}" ]]; then
  HEARTBEAT_URL="https://hb.statuser.cloud/${STATUSER_HEARTBEAT_TOKEN}"
else
  printf 'Error: set STATUSER_HEARTBEAT_URL or STATUSER_HEARTBEAT_TOKEN\n' >&2
  exit 2
fi

if ! [[ "${HEARTBEAT_URL}" =~ ^https?://[^[:space:]\"\'\\]+$ ]]; then
  printf 'Error: invalid heartbeat URL format\n' >&2
  exit 2
fi

if ! command -v curl >/dev/null 2>&1; then
  printf 'Error: required command "curl" not found\n' >&2
  exit 1
fi

set +e
"$@"
rc=$?
set -e

if [[ "${rc}" -eq 0 ]]; then
  ping_url="${HEARTBEAT_URL}"
  ping_kind="ok"
else
  ping_url="${HEARTBEAT_URL}/fail"
  ping_kind="fail"
fi

if ! printf 'url = "%s"\n' "${ping_url}" | curl -fsS --max-time 10 --retry 3 --retry-delay 2 -X POST --config - -o /dev/null 2>/dev/null; then
  printf 'Warning: failed to send Statuser %s heartbeat\n' "${ping_kind}" >&2
fi

exit "${rc}"
