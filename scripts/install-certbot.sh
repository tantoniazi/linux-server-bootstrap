#!/usr/bin/env bash
#
# Install Certbot and python3-certbot-nginx for Let's Encrypt.
# Enables certbot.timer for automatic renewal.
# Idempotent.
#

set -euo pipefail

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

if command -v certbot &>/dev/null; then
  log_info "Certbot already installed: $(certbot --version 2>&1 | head -1)"
  systemctl enable certbot.timer 2>/dev/null || true
  systemctl start certbot.timer 2>/dev/null || true
  log_ok "Certbot timer enabled"
  exit 0
fi

log_info "Installing Certbot and python3-certbot-nginx..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq certbot python3-certbot-nginx

systemctl enable certbot.timer
systemctl start certbot.timer 2>/dev/null || true

log_ok "Certbot installed. To obtain a certificate run: certbot --nginx -d example.com"
