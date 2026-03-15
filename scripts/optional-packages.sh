#!/usr/bin/env bash
#
# Optional: Node.js (LTS), Git, htop, swap file.
# Idempotent.
#

set -euo pipefail

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

# Git
if ! command -v git &>/dev/null; then
  log_info "Installing Git..."
  DEBIAN_FRONTEND=noninteractive apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git
  log_ok "Git installed"
else
  log_info "Git already installed"
fi

# htop and monitoring
for pkg in htop iotop; do
  if ! dpkg -l "$pkg" &>/dev/null; then
    log_info "Installing $pkg..."
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$pkg"
  fi
done
log_ok "Monitoring tools (htop, iotop) installed or present"

# Node.js LTS (NodeSource)
if ! command -v node &>/dev/null; then
  log_info "Installing Node.js LTS..."
  curl -fsSL https://deb.nodesource.com/setup_lts.x | bash -
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nodejs
  log_ok "Node.js installed: $(node --version)"
else
  log_info "Node.js already installed: $(node --version)"
fi

# Swap file (1GB if no swap present)
if [[ -z "$(swapon --show=NAME --noheadings)" ]]; then
  SWAPFILE="/swapfile"
  SWAP_MB="${SWAP_MB:-1024}"
  log_info "Creating swap file ${SWAPFILE} (${SWAP_MB}MB)..."
  fallocate -l "${SWAP_MB}M" "${SWAPFILE}" 2>/dev/null || dd if=/dev/zero of="${SWAPFILE}" bs=1M count="${SWAP_MB}"
  chmod 600 "${SWAPFILE}"
  mkswap "${SWAPFILE}"
  swapon "${SWAPFILE}"
  if ! grep -q "${SWAPFILE}" /etc/fstab; then
    echo "${SWAPFILE} none swap sw 0 0" >> /etc/fstab
  fi
  log_ok "Swap enabled (${SWAP_MB}MB)"
else
  log_info "Swap already configured"
fi

log_ok "Optional packages completed"
