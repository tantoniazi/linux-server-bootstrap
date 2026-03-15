# Setup Guide

## Supported Systems

- **Ubuntu** 20.04, 22.04, 24.04
- **Debian** 11, 12, 13

The bootstrap must be run as **root** (e.g. via `sudo`).

## Prerequisites

- Fresh or existing Linux VPS with one of the supported distributions
- Root or sudo access
- Network connectivity for `apt` and optional package sources

## Installation

### 1. Clone the repository

```bash
git clone https://github.com/your-org/linux-server-bootstrap.git
cd linux-server-bootstrap
```

Or copy the project onto the server via SCP/rsync.

### 2. Run the bootstrap

```bash
sudo bash scripts/setup-server.sh
```

This will:

1. Update the system and enable automatic security updates  
2. Install dependencies  
3. Install Docker and Docker Compose plugin  
4. Install and configure Nginx (gzip, HTTP/2-ready, security headers)  
5. Configure UFW firewall (SSH, HTTP, HTTPS)  
6. Install and configure Fail2ban (SSH + Nginx)  
7. Harden SSH (e.g. `PermitRootLogin no`, `MaxAuthTries 3`)  
8. Install Certbot for Let's Encrypt  
9. Apply Nginx security headers and kernel hardening  
10. Create the `deploy` user (sudo, SSH key support)  

### 3. Optional: install extra packages

To also install Node.js LTS, Git, htop/iotop, and a swap file:

```bash
sudo bash scripts/setup-server.sh --with-optional
```

### 4. Skip selected components

- `--skip-docker` — do not install Docker  
- `--skip-nginx` — do not install Nginx  
- `--skip-certbot` — do not install Certbot  

Example:

```bash
sudo bash scripts/setup-server.sh --skip-certbot
```

## After bootstrap

1. **Add your SSH key for the deploy user**  
   Copy your public key to the server:
   ```bash
   ssh-copy-id deploy@your-server-ip
   ```
   Or place the key in `config/ssh/deploy_authorized_keys` before running the bootstrap.

2. **Obtain an SSL certificate** (when Nginx and your domain are ready):
   ```bash
   sudo certbot --nginx -d example.com
   ```

3. **Optional: disable password authentication for SSH**  
   After confirming key-based login works, set in `/etc/ssh/sshd_config.d/` or main `sshd_config`:
   ```text
   PasswordAuthentication no
   ```
   Then restart SSH: `sudo systemctl restart sshd` (or `ssh` on some systems).

## Deploy user

- **Username:** `deploy` (override with `DEPLOY_USER=myuser`)  
- **Sudo:** NOPASSWD by default (restrict in `/etc/sudoers.d/deploy` if needed)  
- **Home:** `/home/deploy`  
- **Docker:** User is in the `docker` group and can run `docker` without sudo (after re-login or reboot).

## Re-running the bootstrap

The scripts are **idempotent**: safe to run multiple times. Already-installed packages and existing configuration are detected and updated only when necessary.
