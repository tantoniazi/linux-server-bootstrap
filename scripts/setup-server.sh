#!/usr/bin/env bash
#
# linux-server-bootstrap - Main entrypoint
# Orchestrates all setup steps for a production-ready Linux server.
# Idempotent and safe to re-run.
#
# Usage: sudo bash scripts/setup-server.sh [OPTIONS]
# Options: --skip-docker, --skip-nginx, --skip-certbot, --with-optional
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_DIR="${REPO_ROOT}/config"
LOG_PREFIX="[linux-server-bootstrap]"

# --- Options ---
SKIP_DOCKER=false
SKIP_NGINX=false
SKIP_CERTBOT=false
WITH_OPTIONAL=false

for arg in "$@"; do
  case "$arg" in
    --skip-docker)   SKIP_DOCKER=true ;;
    --skip-nginx)    SKIP_NGINX=true ;;
    --skip-certbot)  SKIP_CERTBOT=true ;;
    --with-optional) WITH_OPTIONAL=true ;;
    -h|--help)
      echo "Usage: sudo bash scripts/setup-server.sh [OPTIONS]"
      echo "Options:"
      echo "  --skip-docker    Skip Docker installation"
      echo "  --skip-nginx     Skip Nginx installation"
      echo "  --skip-certbot   Skip Certbot installation"
      echo "  --with-optional  Install optional: Node.js, Git, htop, swap"
      exit 0
      ;;
  esac
done

log_info()  { echo "${LOG_PREFIX} [INFO] $*"; }
log_ok()    { echo "${LOG_PREFIX} [SUCCESS] $*"; }
log_warn()  { echo "${LOG_PREFIX} [WARN] $*"; }
log_err()   { echo "${LOG_PREFIX} [ERROR] $*" >&2; }

check_root() {
  if [[ "$(id -u)" -ne 0 ]]; then
    log_err "This script must be run as root (e.g. sudo bash scripts/setup-server.sh)"
    exit 1
  fi
}

check_os() {
  if [[ -f /etc/os-release ]]; then
    . /etc/os-release
    case "$ID" in
      ubuntu) [[ "$VERSION_ID" == "20.04" || "$VERSION_ID" == "22.04" || "$VERSION_ID" == "24.04" ]] && return 0 ;;
      debian) [[ "$VERSION_ID" == "11" || "$VERSION_ID" == "12" || "$VERSION_ID" == "13" ]] && return 0 ;;
    esac
  fi
  log_err "Unsupported OS. Supported: Ubuntu 20.04+, 22.04+, Debian 11+, 12+"
  exit 1
}

run_script() {
  local script="$1"
  local name="${2:-$script}"
  if [[ -x "$script" ]]; then
    log_info "Running: $name"
    bash "$script" || { log_err "Failed: $name"; return 1; }
    log_ok "$name completed"
  else
    log_warn "Script not found or not executable: $script"
  fi
}

main() {
  check_root
  check_os
  log_info "Starting server bootstrap (REPO_ROOT=${REPO_ROOT})"

  # 1. System update
  run_script "${SCRIPT_DIR}/system-updates.sh" "system-updates"

  # 2. Dependencies (handled inside install scripts where needed)

  # 3. Docker
  if [[ "$SKIP_DOCKER" != true ]]; then
    run_script "${SCRIPT_DIR}/install-docker.sh" "install-docker"
  else
    log_info "Skipping Docker (--skip-docker)"
  fi

  # 4. Nginx
  if [[ "$SKIP_NGINX" != true ]]; then
    run_script "${SCRIPT_DIR}/install-nginx.sh" "install-nginx"
  else
    log_info "Skipping Nginx (--skip-nginx)"
  fi

  # 5. Firewall
  run_script "${SCRIPT_DIR}/configure-firewall.sh" "configure-firewall"

  # 6. Fail2ban
  run_script "${SCRIPT_DIR}/configure-fail2ban.sh" "configure-fail2ban"

  # 7. Deploy user (create before SSH hardening so root can be disabled safely)
  run_script "${SCRIPT_DIR}/create-deploy-user.sh" "create-deploy-user"

  # 8. SSH hardening (after deploy user exists; add SSH key before disabling root/password)
  run_script "${SCRIPT_DIR}/security-hardening.sh" "security-hardening"

  # 9. Certbot
  if [[ "$SKIP_CERTBOT" != true ]]; then
    run_script "${SCRIPT_DIR}/install-certbot.sh" "install-certbot"
  else
    log_info "Skipping Certbot (--skip-certbot)"
  fi

  # 10. Security headers (Nginx) - applied in install-nginx.sh
  if [[ "$SKIP_NGINX" != true && -d "${CONFIG_DIR}/nginx" ]]; then
    log_info "Nginx security headers configured via install-nginx.sh"
  fi

  # Optional modules
  if [[ "$WITH_OPTIONAL" == true ]]; then
    run_script "${SCRIPT_DIR}/optional-packages.sh" "optional-packages"
  fi

  log_ok "Bootstrap complete. Server is ready for production use."
}

main "$@"
