#!/usr/bin/env bash
#
# Install Nginx with gzip, HTTP/2, and security headers.
# Idempotent.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_DIR="${REPO_ROOT}/config/nginx"

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }

if ! command -v nginx &>/dev/null; then
  log_info "Installing Nginx..."
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx
  systemctl enable nginx
else
  log_info "Nginx already installed"
fi

# Security headers snippet (included in server block)
HEADERS_SNIPPET="/etc/nginx/snippets/security-headers.conf"
mkdir -p /etc/nginx/snippets
if [[ -f "${CONFIG_DIR}/security-headers.conf" ]]; then
  cp "${CONFIG_DIR}/security-headers.conf" "${HEADERS_SNIPPET}"
  log_info "Applied security-headers snippet"
else
  cat > "${HEADERS_SNIPPET}" << 'HEADERS'
# Security headers
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-XSS-Protection "1; mode=block" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
HEADERS
  log_info "Created default security-headers snippet"
fi

# Options included in http {} via conf.d (idempotent)
BOOTSTRAP_OPTIONS="/etc/nginx/conf.d/bootstrap-options.conf"
mkdir -p /etc/nginx/conf.d
if [[ ! -f "${BOOTSTRAP_OPTIONS}" ]]; then
  log_info "Creating nginx bootstrap options (server_tokens, gzip)..."
  cat > "${BOOTSTRAP_OPTIONS}" << 'NGINXOPTS'
# Applied by linux-server-bootstrap
server_tokens off;
gzip on;
gzip_vary on;
gzip_proxied any;
gzip_comp_level 6;
gzip_types text/plain text/css text/xml application/json application/javascript application/xml application/xml+rss;
NGINXOPTS
fi

# Default site: include security headers and HTTP/2 (when SSL is used)
DEFAULT_SITE="/etc/nginx/sites-available/default"
if [[ -f "${CONFIG_DIR}/default.conf" ]]; then
  cp "${CONFIG_DIR}/default.conf" "${DEFAULT_SITE}"
  log_info "Applied custom default site from config"
else
  # Ensure default has include for security headers
  if [[ -f "${DEFAULT_SITE}" ]] && ! grep -q "security-headers.conf" "${DEFAULT_SITE}"; then
    sed -i '/server_name _;/a \        include /etc/nginx/snippets/security-headers.conf;' "${DEFAULT_SITE}" 2>/dev/null || true
  fi
fi

nginx -t && systemctl reload nginx
log_ok "Nginx installed and configured (gzip, security headers, server_tokens off)"
