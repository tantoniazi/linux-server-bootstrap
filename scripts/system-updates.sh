#!/usr/bin/env bash
#
# System updates and unattended-upgrades (automatic security updates).
# Idempotent.
#

set -euo pipefail

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

log_info "Updating package lists..."
apt-get update -qq

log_info "Upgrading packages..."
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y -qq

log_info "Removing unused packages..."
DEBIAN_FRONTEND=noninteractive apt-get autoremove -y -qq

# Enable automatic security updates
if ! dpkg -l unattended-upgrades &>/dev/null; then
  log_info "Installing unattended-upgrades..."
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq unattended-upgrades
fi

# Configure to enable automatic security updates
CONF="/etc/apt/apt.conf.d/20auto-upgrades"
if ! grep -q 'APT::Periodic::Unattended-Upgrade "1"' "${CONF}" 2>/dev/null; then
  log_info "Configuring automatic security updates..."
  cat > "${CONF}" << 'AUTOUP'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
AUTOUP
  log_ok "Automatic security updates enabled"
else
  log_info "Automatic security updates already configured"
fi

log_ok "System updates completed"
