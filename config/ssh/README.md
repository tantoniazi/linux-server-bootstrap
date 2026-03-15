# SSH config

- **sshd_config** — Reference for SSH hardening options. The bootstrap applies these via `/etc/ssh/sshd_config.d/99-bootstrap-hardening.conf` (PermitRootLogin no, MaxAuthTries, etc.).

- **deploy_authorized_keys** — Optional. If this file exists, its contents are copied to `/home/deploy/.ssh/authorized_keys` when the deploy user is created. Add one public key per line so the deploy user can log in without password. Create the file and add your keys before running the bootstrap, or use `ssh-copy-id deploy@server` after.
