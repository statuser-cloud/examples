#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

# MySQL / MariaDB backup with gzip verification, isolated rotation, and Statuser Heartbeat.
# Required: MYSQL_DATABASE and either STATUSER_HEARTBEAT_URL or STATUSER_HEARTBEAT_TOKEN.
# Put credentials in a chmod-600 option file (MYSQL_DEFAULTS_FILE) or ~/.my.cnf.

MYSQL_DATABASE="${MYSQL_DATABASE:-}"
MYSQL_INSTANCE="${MYSQL_INSTANCE:-default}"
MYSQL_DEFAULTS_FILE="${MYSQL_DEFAULTS_FILE:-}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/mysql}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"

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

send_heartbeat() {
  local url="$1"
  local kind="$2"
  command -v curl >/dev/null 2>&1 || return 1
  if ! printf 'url = "%s"\n' "${url}" | curl -fsS --max-time 10 --retry 3 --retry-delay 2 -X POST --config - -o /dev/null 2>/dev/null; then
    printf 'Warning: failed to send Statuser %s heartbeat\n' "${kind}" >&2
    return 1
  fi
}

TMP_FILE=""
FAIL_PING_SENT=0

send_fail_once() {
  if [[ -n "${TMP_FILE}" ]]; then
    rm -f -- "${TMP_FILE}"
    TMP_FILE=""
  fi
  if [[ "${FAIL_PING_SENT}" -eq 0 ]]; then
    FAIL_PING_SENT=1
    send_heartbeat "${HEARTBEAT_URL}/fail" "fail" || true
  fi
}

on_error() {
  local rc=$?
  trap - ERR
  send_fail_once
  exit "${rc}"
}

fail_and_exit() {
  local rc="$1"
  local msg="$2"
  printf '%s\n' "${msg}" >&2
  send_fail_once
  exit "${rc}"
}

trap on_error ERR

if [[ -z "${MYSQL_DATABASE}" ]]; then
  fail_and_exit 2 'Error: MYSQL_DATABASE is required'
fi

if ! [[ "${RETENTION_DAYS}" =~ ^[0-9]+$ ]]; then
  fail_and_exit 2 'Error: RETENTION_DAYS must be a non-negative integer'
fi

if [[ -n "${MYSQL_DEFAULTS_FILE}" && ! -r "${MYSQL_DEFAULTS_FILE}" ]]; then
  fail_and_exit 2 "Error: MYSQL_DEFAULTS_FILE is not readable: ${MYSQL_DEFAULTS_FILE}"
fi

for cmd in mysqldump gzip curl; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    fail_and_exit 1 "Error: required command \"${cmd}\" not found"
  fi
done

DEFAULTS_SCOPE="default"
if [[ -n "${MYSQL_DEFAULTS_FILE}" ]]; then
  DEFAULTS_SCOPE="$(cd -- "$(dirname -- "${MYSQL_DEFAULTS_FILE}")" && pwd)/$(basename -- "${MYSQL_DEFAULTS_FILE}")"
fi

SAFE_INSTANCE="${MYSQL_INSTANCE//[^a-zA-Z0-9._-]/_}"
SAFE_DB="${MYSQL_DATABASE//[^a-zA-Z0-9._-]/_}"
SCOPE_HASH="$(printf '%s' "${MYSQL_INSTANCE}:${DEFAULTS_SCOPE}:${MYSQL_DATABASE}" | cksum | cut -d' ' -f1)"
TARGET_DIR="${BACKUP_DIR}/${SAFE_INSTANCE}/${SAFE_DB}-${SCOPE_HASH}"

mkdir -p -- "${TARGET_DIR}"

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT_FILE="${TARGET_DIR}/${STAMP}-$$.sql.gz"
TMP_FILE="$(mktemp "${TARGET_DIR}/.${STAMP}-$$-XXXXXX.tmp")"

DUMP_ARGS=()
if [[ -n "${MYSQL_DEFAULTS_FILE}" ]]; then
  # Must come first among mysqldump flags.
  DUMP_ARGS+=("--defaults-extra-file=${MYSQL_DEFAULTS_FILE}")
fi
DUMP_ARGS+=(--single-transaction --quick --events --routines --triggers "${MYSQL_DATABASE}")

mysqldump "${DUMP_ARGS[@]}" | gzip -c > "${TMP_FILE}"

if [[ ! -s "${TMP_FILE}" ]]; then
  fail_and_exit 1 'Error: backup archive is empty'
fi

gzip -t "${TMP_FILE}"
mv -n -- "${TMP_FILE}" "${OUT_FILE}"
if [[ ! -e "${OUT_FILE}" || -e "${TMP_FILE}" ]]; then
  fail_and_exit 1 'Error: failed to move backup archive into target path'
fi
TMP_FILE=""

# Clean up only older backups inside this instance+database directory.
find "${TARGET_DIR}" -maxdepth 1 -type f -name '*.sql.gz' ! -name "$(basename -- "${OUT_FILE}")" -mtime +"${RETENTION_DAYS}" -delete

send_heartbeat "${HEARTBEAT_URL}" "ok" || true
printf 'MySQL backup saved: %s\n' "${OUT_FILE}"
