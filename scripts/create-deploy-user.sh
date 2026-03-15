#!/usr/bin/env bash
#
# Create deploy user with home dir, sudo, and SSH key support.
# Idempotent. Disable root SSH only after deploy user exists and has key (optional).
#

set -euo pipefail

DEPLOY_USER="${DEPLOY_USER:-deploy}"
DEPLOY_GROUP="${DEPLOY_USER}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

if id "${DEPLOY_USER}" &>/dev/null; then
  log_info "User ${DEPLOY_USER} already exists"
  # Ensure in sudo group
  if groups "${DEPLOY_USER}" | grep -q sudo; then
    log_info "User ${DEPLOY_USER} already has sudo"
  else
    usermod -aG sudo "${DEPLOY_USER}"
    log_ok "Added ${DEPLOY_USER} to sudo group"
  fi
  # Ensure .ssh and permissions
  HOME_DIR="$(getent passwd "${DEPLOY_USER}" | cut -d: -f6)"
  mkdir -p "${HOME_DIR}/.ssh"
  chown "${DEPLOY_USER}:${DEPLOY_GROUP}" "${HOME_DIR}/.ssh"
  chmod 700 "${HOME_DIR}/.ssh"
  if [[ -f "${HOME_DIR}/.ssh/authorized_keys" ]]; then
    chmod 600 "${HOME_DIR}/.ssh/authorized_keys"
    chown "${DEPLOY_USER}:${DEPLOY_GROUP}" "${HOME_DIR}/.ssh/authorized_keys"
  fi
  log_ok "Deploy user ${DEPLOY_USER} verified"
  exit 0
fi

log_info "Creating deploy user: ${DEPLOY_USER}..."
useradd -m -s /bin/bash -c "Deploy user for application deployment" "${DEPLOY_USER}"
usermod -aG sudo "${DEPLOY_USER}"

# Sudo without password (optional, for CI/deploy scripts). Comment out to require password.
SUDOERS_FILE="/etc/sudoers.d/${DEPLOY_USER}"
if [[ ! -f "${SUDOERS_FILE}" ]]; then
  echo "${DEPLOY_USER} ALL=(ALL) NOPASSWD:ALL" > "${SUDOERS_FILE}"
  chmod 440 "${SUDOERS_FILE}"
  log_info "Sudo NOPASSWD configured for ${DEPLOY_USER} (edit ${SUDOERS_FILE} to restrict)"
fi

mkdir -p "/home/${DEPLOY_USER}/.ssh"
chown "${DEPLOY_USER}:${DEPLOY_GROUP}" "/home/${DEPLOY_USER}/.ssh"
chmod 700 "/home/${DEPLOY_USER}/.ssh"

# If you have a key to add, place it in config/ssh/deploy_authorized_keys or set DEPLOY_AUTHORIZED_KEY
AUTH_KEYS="/home/${DEPLOY_USER}/.ssh/authorized_keys"
if [[ -f "${REPO_ROOT}/config/ssh/deploy_authorized_keys" ]]; then
  cp "${REPO_ROOT}/config/ssh/deploy_authorized_keys" "${AUTH_KEYS}"
  chown "${DEPLOY_USER}:${DEPLOY_GROUP}" "${AUTH_KEYS}"
  chmod 600 "${AUTH_KEYS}"
  log_ok "Added authorized_keys from config"
elif [[ -n "${DEPLOY_AUTHORIZED_KEY:-}" ]]; then
  echo "${DEPLOY_AUTHORIZED_KEY}" >> "${AUTH_KEYS}"
  chown "${DEPLOY_USER}:${DEPLOY_GROUP}" "${AUTH_KEYS}"
  chmod 600 "${AUTH_KEYS}"
  log_ok "Added authorized_key from env"
else
  touch "${AUTH_KEYS}"
  chown "${DEPLOY_USER}:${DEPLOY_GROUP}" "${AUTH_KEYS}"
  chmod 600 "${AUTH_KEYS}"
  log_info "No SSH key provided. Add keys to ${AUTH_KEYS} or config/ssh/deploy_authorized_keys, then disable root login."
fi

log_ok "Deploy user ${DEPLOY_USER} created. Add your SSH key to authorized_keys before disabling root SSH."
