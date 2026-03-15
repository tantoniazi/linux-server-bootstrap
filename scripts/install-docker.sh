#!/usr/bin/env bash
#
# Install Docker CE and Docker Compose plugin.
# Idempotent: skips if docker is already installed.
#

set -euo pipefail

DEPLOY_USER="${DEPLOY_USER:-deploy}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

log_info()  { echo "[INFO] $*"; }
log_ok()    { echo "[SUCCESS] $*"; }
log_warn()  { echo "[WARN] $*"; }

if command -v docker &>/dev/null; then
  log_info "Docker already installed: $(docker --version)"
  # Ensure compose plugin
  if docker compose version &>/dev/null; then
    log_info "Docker Compose plugin already available"
  else
    log_info "Installing Docker Compose plugin..."
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker-compose-plugin
  fi
  # Ensure deploy user in docker group
  if getent group docker &>/dev/null && id "${DEPLOY_USER}" &>/dev/null; then
    if groups "${DEPLOY_USER}" | grep -q docker; then
      log_info "User ${DEPLOY_USER} already in docker group"
    else
      usermod -aG docker "${DEPLOY_USER}"
      log_ok "Added ${DEPLOY_USER} to docker group"
    fi
  fi
  log_ok "Docker setup verified"
  exit 0
fi

log_info "Installing Docker CE and dependencies..."

# Dependencies
DEBIAN_FRONTEND=noninteractive apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  ca-certificates \
  curl \
  gnupg \
  lsb-release

# Docker GPG and repo (Ubuntu/Debian)
KEYRING="/usr/share/keyrings/docker-archive-keyring.gpg"
if [[ ! -f "$KEYRING" ]]; then
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o "$KEYRING"
fi

. /etc/os-release
DISTRO="${ID}"
if [[ "$ID" == "debian" ]]; then
  DISTRO="debian"
fi

LIST_FILE="/etc/apt/sources.list.d/docker.list"
if [[ ! -f "$LIST_FILE" ]]; then
  echo "deb [arch=$(dpkg --print-architecture) signed-by=${KEYRING}] https://download.docker.com/linux/${DISTRO} ${VERSION_CODENAME:-$(lsb_release -cs)} stable" \
    > "$LIST_FILE"
  apt-get update -qq
fi

log_info "Installing docker-ce and docker-compose-plugin..."
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

systemctl enable docker
systemctl start docker

if id "${DEPLOY_USER}" &>/dev/null; then
  usermod -aG docker "${DEPLOY_USER}"
  log_ok "Added ${DEPLOY_USER} to docker group"
fi

log_ok "Docker installed: $(docker --version); Docker Compose: $(docker compose version 2>/dev/null || true)"
