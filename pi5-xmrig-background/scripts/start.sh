#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/start.sh [--foreground] [--env-file PATH]

Defaults:
  - Runs in background via nohup
  - Writes logs to logs/xmrig.log
  - Writes PID to run/xmrig.pid

Environment (from .env by default):
  XMRIG_BIN (default: $HOME/xmrig/build/xmrig)
  POOL      (required)
  WALLET    (required; do not commit)
  RIG_ID    (optional; default: pi5)
  THREADS   (optional; default: 3)
  EXTRA_ARGS (optional; default: empty; --randomx-no-numa is always enforced)
EOF
}

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)"

foreground=0
env_file="${REPO_ROOT}/.env"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --foreground)
      foreground=1
      shift
      ;;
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
POOL="${POOL:-}"
WALLET="${WALLET:-}"
RIG_ID="${RIG_ID:-pi5}"
THREADS="${THREADS:-3}"
EXTRA_ARGS="${EXTRA_ARGS:-}"

if [[ -z "${POOL}" ]]; then
  echo "Error: POOL is required. Set it in ${env_file}." >&2
  exit 1
fi
if [[ -z "${WALLET}" ]]; then
  echo "Error: WALLET is required. Set it in ${env_file} (do not commit it)." >&2
  exit 1
fi
if [[ ! -x "${XMRIG_BIN}" ]]; then
  echo "Error: XMRIG_BIN is not executable: ${XMRIG_BIN}" >&2
  echo "Hint: build xmrig at ~/xmrig/build/xmrig or set XMRIG_BIN in ${env_file}." >&2
  exit 1
fi
if ! [[ "${THREADS}" =~ ^[0-9]+$ ]]; then
  echo "Error: THREADS must be an integer (got: ${THREADS})." >&2
  exit 1
fi
if [[ "${THREADS}" -lt 1 ]]; then
  echo "Error: THREADS must be >= 1." >&2
  exit 1
fi
if [[ "${THREADS}" -gt 4 ]]; then
  echo "Warning: THREADS=${THREADS} may overheat/throttle a Pi 5. Consider 3 (default) or 4 max." >&2
fi

mkdir -p "${REPO_ROOT}/logs" "${REPO_ROOT}/run"
log_file="${REPO_ROOT}/logs/xmrig.log"
pid_file="${REPO_ROOT}/run/xmrig.pid"

is_running() {
  local pid="$1"
  [[ -n "${pid}" ]] || return 1
  [[ "${pid}" =~ ^[0-9]+$ ]] || return 1
  kill -0 "${pid}" 2>/dev/null || return 1
  # Ensure it's xmrig (best-effort; avoids stopping unrelated processes).
  if [[ -r "/proc/${pid}/cmdline" ]]; then
    tr '\0' ' ' < "/proc/${pid}/cmdline" | grep -q -- "${XMRIG_BIN}" || return 1
  fi
  return 0
}

if [[ -f "${pid_file}" ]]; then
  existing_pid="$(cat "${pid_file}" 2>/dev/null || true)"
  if is_running "${existing_pid}"; then
    echo "XMRig already running (pid ${existing_pid})."
    echo "Log: ${log_file}"
    exit 0
  fi
  rm -f "${pid_file}"
fi

# Enforce the critical Pi 5 fix even if user forgets it.
enforced_args=()
if [[ " ${EXTRA_ARGS} " != *" --randomx-no-numa "* ]]; then
  enforced_args+=(--randomx-no-numa)
fi

cmd=(
  "${XMRIG_BIN}"
  -o "${POOL}"
  -u "${WALLET}"
  -p "${RIG_ID}"
  -t "${THREADS}"
  ${EXTRA_ARGS}
  "${enforced_args[@]}"
)

echo "Starting XMRig..."
echo "  Bin: ${XMRIG_BIN}"
echo "  Pool: ${POOL}"
echo "  Rig ID: ${RIG_ID}"
echo "  Threads: ${THREADS}"
echo "  Log: ${log_file}"
echo "  Mode: $([[ "${foreground}" -eq 1 ]] && echo foreground || echo background)"

if [[ "${foreground}" -eq 1 ]]; then
  "${cmd[@]}" 2>&1 | tee -a "${log_file}"
else
  nohup "${cmd[@]}" >> "${log_file}" 2>&1 &
  echo $! > "${pid_file}"
  echo "Started (pid $(cat "${pid_file}"))."
fi

