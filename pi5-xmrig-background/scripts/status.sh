#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/status.sh [--env-file PATH]

Shows whether xmrig (started by this project) is running, plus recent log lines.
EOF
}

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)"

env_file="${REPO_ROOT}/.env"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --env-file)
      env_file="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ -f "${env_file}" ]]; then
  # shellcheck disable=SC1090
  source "${env_file}"
fi

XMRIG_BIN="${XMRIG_BIN:-"${HOME}/xmrig/build/xmrig"}"

pid_file="${REPO_ROOT}/run/xmrig.pid"
log_file="${REPO_ROOT}/logs/xmrig.log"

is_ours_running() {
  local pid="$1"
  [[ -n "${pid}" ]] || return 1
  [[ "${pid}" =~ ^[0-9]+$ ]] || return 1
  kill -0 "${pid}" 2>/dev/null || return 1
  if [[ -r "/proc/${pid}/cmdline" ]]; then
    tr '\0' ' ' < "/proc/${pid}/cmdline" | grep -q -- "${XMRIG_BIN}" || return 1
  fi
  return 0
}

pid=""
if [[ -f "${pid_file}" ]]; then
  pid="$(cat "${pid_file}" 2>/dev/null || true)"
fi

if is_ours_running "${pid}"; then
  echo "Status: RUNNING (pid ${pid})"
else
  if [[ -n "${pid}" ]]; then
    echo "Status: NOT RUNNING (stale pid ${pid})"
  else
    echo "Status: NOT RUNNING"
  fi
fi

echo
if [[ -f "${log_file}" ]]; then
  echo "Last 25 log lines: ${log_file}"
  tail -n 25 "${log_file}" || true

  echo
  echo "Recent hashrate-ish lines (last 10 matches):"
  # XMRig log formats vary by version; match common rate strings.
  grep -E "H/s|hashrate|speed" "${log_file}" | tail -n 10 || true
else
  echo "No log file found at ${log_file}."
fi

