#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/stop.sh [--env-file PATH]

Stops only the xmrig process started by this project (tracked via run/xmrig.pid).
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

is_ours() {
  local pid="$1"
  [[ "${pid}" =~ ^[0-9]+$ ]] || return 1
  kill -0 "${pid}" 2>/dev/null || return 1
  if [[ -r "/proc/${pid}/cmdline" ]]; then
    tr '\0' ' ' < "/proc/${pid}/cmdline" | grep -q -- "${XMRIG_BIN}" || return 1
  fi
  return 0
}

if [[ ! -f "${pid_file}" ]]; then
  echo "No PID file found at ${pid_file}. Nothing to stop."
  exit 0
fi

pid="$(cat "${pid_file}" 2>/dev/null || true)"
if [[ -z "${pid}" ]]; then
  echo "PID file is empty. Removing it."
  rm -f "${pid_file}"
  exit 0
fi

if ! is_ours "${pid}"; then
  echo "PID ${pid} is not a running xmrig started by this project."
  echo "Removing stale PID file."
  rm -f "${pid_file}"
  exit 0
fi

echo "Stopping XMRig (pid ${pid})..."

kill -INT "${pid}" 2>/dev/null || true
for _ in 1 2 3 4 5; do
  if ! kill -0 "${pid}" 2>/dev/null; then
    rm -f "${pid_file}"
    echo "Stopped."
    exit 0
  fi
  sleep 1
done

echo "Still running; sending SIGTERM..."
kill -TERM "${pid}" 2>/dev/null || true
for _ in 1 2 3 4 5; do
  if ! kill -0 "${pid}" 2>/dev/null; then
    rm -f "${pid_file}"
    echo "Stopped."
    exit 0
  fi
  sleep 1
done

echo "Still running; sending SIGKILL..."
kill -KILL "${pid}" 2>/dev/null || true
rm -f "${pid_file}"
echo "Stopped (forced)."

