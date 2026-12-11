#!/usr/bin/env bash
set -Eeuo pipefail

# Sends a Statuser Heartbeat fail signal from systemd OnFailure=.
# Reads STATUSER_HEARTBEAT_URL or STATUSER_HEARTBEAT_TOKEN from EnvironmentFile.

if [[ -n "${STATUSER_HEARTBEAT_URL:-}" ]]; then
  base="${STATUSER_HEARTBEAT_URL%/}"
elif [[ -n "${STATUSER_HEARTBEAT_TOKEN:-}" ]]; then
  base="https://hb.statuser.cloud/${STATUSER_HEARTBEAT_TOKEN}"
else
  printf 'Error: set STATUSER_HEARTBEAT_URL or STATUSER_HEARTBEAT_TOKEN\n' >&2
  exit 2
fi

if ! [[ "${base}" =~ ^https?://[^[:space:]\"\'\\]+$ ]]; then
  printf 'Error: invalid heartbeat URL format\n' >&2
  exit 2
fi

if ! command -v curl >/dev/null 2>&1; then
  printf 'Error: required command "curl" not found\n' >&2
  exit 1
fi

if ! printf 'url = "%s/fail"\n' "${base}" | curl -fsS --max-time 10 --retry 3 --retry-delay 2 -X POST --config - -o /dev/null 2>/dev/null; then
  printf 'Error: failed to send Statuser fail heartbeat\n' >&2
  exit 1
fi
