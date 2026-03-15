#!/usr/bin/env bash
#
# Install and configure Fail2ban for SSH and Nginx.
# Uses config/fail2ban/jail.local.
# Idempotent.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
JAIL_LOCAL_SRC="${REPO_ROOT}/config/fail2ban/jail.local"
JAIL_LOCAL_DST="/etc/fail2ban/jail.local"

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

if ! command -v fail2ban-client &>/dev/null; then
  log_info "Installing Fail2ban..."
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq fail2ban
fi

mkdir -p "$(dirname "${JAIL_LOCAL_DST}")"
if [[ -f "${JAIL_LOCAL_SRC}" ]]; then
  cp "${JAIL_LOCAL_SRC}" "${JAIL_LOCAL_DST}"
  log_info "Applied jail.local from config"
else
  # Default jail.local
  cat > "${JAIL_LOCAL_DST}" << 'JAIL'
[DEFAULT]
bantime = 1h
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port = ssh
filter = sshd
logpath = %(sshd_log)s
maxretry = 5
bantime = 1h

[nginx-http-auth]
enabled = true
filter = nginx-http-auth
port = http,https
logpath = /var/log/nginx/error.log
maxretry = 5
bantime = 1h
JAIL
  log_info "Created default jail.local"
fi

systemctl enable fail2ban
systemctl restart fail2ban 2>/dev/null || systemctl start fail2ban
log_ok "Fail2ban configured and running"
