#!/usr/bin/env bash
#
# Configure UFW: default deny incoming, allow outgoing.
# Allow SSH (22), HTTP (80), HTTPS (443).
# Idempotent.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
UFW_SCRIPT="${REPO_ROOT}/config/ufw/rules.sh"

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

if ! command -v ufw &>/dev/null; then
  log_info "Installing UFW..."
  DEBIAN_FRONTEND=noninteractive apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ufw
fi

# Defaults (idempotent: set every time, no-op if already set)
ufw default deny incoming
ufw default allow outgoing

# Allow SSH, HTTP, HTTPS
for port in 22 80 443; do
  if ufw status | grep -q "${port}/tcp.*ALLOW"; then
    log_info "Port ${port} already allowed"
  else
    ufw allow "${port}/tcp"
    log_info "Allowed port ${port}"
  fi
done

# Optional: run custom rules if present
if [[ -x "${UFW_SCRIPT}" ]]; then
  log_info "Applying custom UFW rules from config..."
  "${UFW_SCRIPT}" || true
fi

# Enable (non-interactive; --force avoids prompt when already enabled)
ufw --force enable 2>/dev/null || true
ufw status | head -20

log_ok "Firewall configured (UFW enabled)"
