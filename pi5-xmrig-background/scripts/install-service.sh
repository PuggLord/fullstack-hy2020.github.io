#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  sudo scripts/install-service.sh [--env-file PATH] [--env-dest /etc/xmrig.env] [--service-name xmrig]

Installs:
  - systemd unit (from systemd/xmrig.service.template)
  - environment file at /etc/xmrig.env (copied from your local .env by default)

Notes:
  - The unit references EnvironmentFile=/etc/xmrig.env (not committed).
  - This script does NOT hardcode secrets, but it may COPY your local .env to /etc/xmrig.env.
EOF
}

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Error: must be run as root (use sudo)." >&2
  exit 1
fi

service_name="xmrig"
env_src="${REPO_ROOT}/.env"
env_dest="/etc/xmrig.env"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --service-name)
      service_name="${2:-}"
      shift 2
      ;;
    --env-file)
      env_src="${2:-}"
      shift 2
      ;;
    --env-dest)
      env_dest="${2:-}"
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

if [[ -z "${service_name}" ]]; then
  echo "Error: --service-name cannot be empty." >&2
  exit 1
fi

install_dir="${REPO_ROOT}"
template="${REPO_ROOT}/systemd/xmrig.service.template"
unit_path="/etc/systemd/system/${service_name}.service"

run_as_user="${SUDO_USER:-}"
if [[ -z "${run_as_user}" || "${run_as_user}" == "root" ]]; then
  echo "Error: couldn't determine a non-root user (SUDO_USER is empty/root)." >&2
  echo "Hint: run from a normal user account with sudo, e.g. 'sudo ./scripts/install-service.sh'." >&2
  exit 1
fi

if ! id "${run_as_user}" >/dev/null 2>&1; then
  echo "Error: user does not exist: ${run_as_user}" >&2
  exit 1
fi

if [[ ! -f "${template}" ]]; then
  echo "Error: missing template: ${template}" >&2
  exit 1
fi

echo "Installing systemd unit to: ${unit_path}"
tmp_unit="$(mktemp)"
sed \
  -e "s|__INSTALL_DIR__|${install_dir}|g" \
  -e "s|__RUN_AS_USER__|${run_as_user}|g" \
  "${template}" > "${tmp_unit}"
install -m 0644 "${tmp_unit}" "${unit_path}"
rm -f "${tmp_unit}"

if [[ -f "${env_dest}" ]]; then
  echo "Environment file already exists: ${env_dest}"
  echo "Leaving it as-is."
else
  if [[ ! -f "${env_src}" ]]; then
    echo "Error: env source file not found: ${env_src}" >&2
    echo "Create it first: cp config/xmrig.env.example .env && edit .env" >&2
    exit 1
  fi
  echo "Copying env file to: ${env_dest}"
  install -m 0600 "${env_src}" "${env_dest}"
fi

echo "Creating runtime directories (owned by ${run_as_user})..."
install -d -m 0755 -o "${run_as_user}" -g "${run_as_user}" "${install_dir}/logs" "${install_dir}/run"

echo "Reloading systemd and enabling service..."
systemctl daemon-reload
systemctl enable --now "${service_name}.service"

echo
echo "Done."
echo "Useful commands:"
echo "  systemctl status ${service_name} --no-pager"
echo "  journalctl -u ${service_name} -n 200 --no-pager"

