# Troubleshooting

## Bootstrap fails or exits early

- **Run as root:** `sudo bash scripts/setup-server.sh`
- **Check OS:** Only Ubuntu 20.04+ and Debian 11+ are supported; the script checks `/etc/os-release`.
- **Network/DNS:** Ensure `apt update` works and packages can be downloaded.
- **Disk space:** Ensure enough free space for packages and Docker images.

## Locked out after SSH hardening

If you set `PermitRootLogin no` or `PasswordAuthentication no` before the deploy user has key access:

1. Use the provider’s console (e.g. recovery/VM console) to log in as root.
2. Restore SSH access:
   - Add your public key to `/home/deploy/.ssh/authorized_keys`, or
   - Temporarily set `PasswordAuthentication yes` and/or `PermitRootLogin yes` in `/etc/ssh/sshd_config` or `/etc/ssh/sshd_config.d/`, then run `systemctl restart sshd` (or `ssh`).
3. Test login as `deploy` (with key or password) before disabling password or root again.

## UFW blocks access

- **SSH:** Ensure port 22 is allowed: `ufw allow 22/tcp` then `ufw reload`.
- **App port:** Add in `config/ufw/rules.sh`, e.g. `ufw allow 8080/tcp`, and re-run the firewall script or run the command manually.

## Docker permission denied for deploy user

- Confirm deploy is in the docker group: `groups deploy` (should include `docker`).
- User must log out and back in (or start a new session) for group changes to apply. Alternatively: `newgrp docker`.

## Nginx won’t start or reload

- Test config: `nginx -t`
- Check syntax in `/etc/nginx/sites-available/default` and `/etc/nginx/conf.d/`.
- Ensure no other process is using port 80/443: `ss -tlnp | grep -E ':80|:443'`

## Certbot fails

- Ensure Nginx is running and the domain points to this server (A/AAAA records).
- Port 80 must be reachable from the internet for HTTP-01 challenge.
- Run: `sudo certbot --nginx -d yourdomain.com` and follow prompts.

## Fail2ban bans your IP

- List jails: `sudo fail2ban-client status`
- Unban: `sudo fail2ban-client set sshd unbanip YOUR_IP`
- Adjust `maxretry` and `bantime` in `/etc/fail2ban/jail.local` if needed.

## NodeSource (optional Node.js) fails

- The optional step uses NodeSource’s setup script. If it fails, install Node.js from your distro (`apt install nodejs`) or use another method (e.g. nvm) and skip `--with-optional` or the Node.js part of the optional script.

## Idempotency and re-runs

- Scripts are designed to be re-run safely: they check for existing installs and config.
- To force re-apply configs, you may need to remove or edit the target files (e.g. under `/etc/`) and run the bootstrap again. Back up any custom changes first.
