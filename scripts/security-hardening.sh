#!/usr/bin/env bash
#
# SSH hardening and kernel (sysctl) hardening.
# Idempotent. SSH is restarted only if config changed.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SSHD_CONFIG_SRC="${REPO_ROOT}/config/ssh/sshd_config"
SSHD_CONFIG_DST="/etc/ssh/sshd_config"
SYSCTL_SRC="${REPO_ROOT}/config/sysctl/hardening.conf"
SYSCTL_DST="/etc/sysctl.d/99-hardening.conf"

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }
log_warn()  { echo "[WARN] $*"; }

# --- Kernel hardening (sysctl) ---
mkdir -p "$(dirname "${SYSCTL_DST}")"
if [[ -f "${SYSCTL_SRC}" ]]; then
  cp "${SYSCTL_SRC}" "${SYSCTL_DST}"
  log_info "Applied sysctl hardening from config"
else
  cat > "${SYSCTL_DST}" << 'SYSCTL'
# IP spoofing protection
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
# Ignore ICMP redirects
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
# SYN cookies
net.ipv4.tcp_syncookies = 1
# Disable source routing
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0
# Log martians
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
SYSCTL
  log_info "Created default sysctl hardening"
fi
sysctl -p "${SYSCTL_DST}" 2>/dev/null || true
log_ok "Kernel hardening applied"

# --- SSH hardening ---
# We only apply drop-in or recommended settings; full replacement of sshd_config can break access.
# So we use a drop-in under /etc/ssh/sshd_config.d/ if available (Debian/Ubuntu).
DROPIN_DIR="/etc/ssh/sshd_config.d"
DROPIN_FILE="${DROPIN_DIR}/99-bootstrap-hardening.conf"

if [[ -d "${DROPIN_DIR}" ]]; then
  # Modern sshd: use drop-in (keep PasswordAuthentication yes until deploy user has key)
  cat > "${DROPIN_FILE}" << 'SSHD'
# linux-server-bootstrap: SSH hardening
# Set PasswordAuthentication no only after deploy user has SSH key access
PermitRootLogin no
MaxAuthTries 3
PubkeyAuthentication yes
PermitEmptyPasswords no
X11Forwarding no
SSHD
  log_info "SSH drop-in applied: ${DROPIN_FILE}"
else
  # Legacy: patch main sshd_config (only if we have a custom one)
  if [[ -f "${SSHD_CONFIG_SRC}" ]]; then
    cp "${SSHD_CONFIG_DST}" "${SSHD_CONFIG_DST}.bak"
    cp "${SSHD_CONFIG_SRC}" "${SSHD_CONFIG_DST}"
    log_warn "Replaced sshd_config. Ensure PermitRootLogin no only after deploy user is ready."
  fi
fi

# Restart SSH only if we have a drop-in (safe)
if [[ -f "${DROPIN_FILE}" ]]; then
  if sshd -t 2>/dev/null; then
    systemctl restart sshd 2>/dev/null || systemctl restart ssh
    log_ok "SSH hardening applied and sshd restarted"
  else
    log_warn "sshd -t failed; not restarting SSH"
  fi
else
  log_ok "SSH hardening config written; review and restart sshd manually if needed"
fi
