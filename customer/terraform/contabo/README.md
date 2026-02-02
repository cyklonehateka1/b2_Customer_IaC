# Contabo VPS setup (existing box)

Terraform does not create a VPS. It SSHs into your existing Contabo VPS, uploads `setup.sh`, and runs it. The script installs and configures everything.

## What gets configured

- **System:** apt update/upgrade, packages (curl, wget, git, jq, ufw, fail2ban, cron, logrotate), timezone, sysctl (somaxconn, file-max), optional SSH key-only
- **Containers:** Docker, Docker Compose plugin
- **Proxy:** Nginx (`/etc/nginx/snippets-app/`), sample API site in `/opt/b2-shopping/nginx/sites-available/api`
- **DB:** PostgreSQL client, PgBouncer (`/etc/pgbouncer/`; you set `userlist.txt` and DB credentials)
- **Cache:** redis-tools
- **Backups:** rclone, `/opt/b2-shopping/scripts/backup-db.sh` (set PGDATABASE=b2_shopping, rclone remote, cron)
- **TLS:** Certbot, python3-certbot-nginx
- **Security:** UFW (SSH, 80, 443; 5432/6379/6432/9100 localhost only), Fail2Ban
- **Monitoring:** Prometheus node exporter (9100, localhost)
- **Paths:** `/opt/b2-shopping/{config,logs,backups,data,nginx,traefik,ssl/certs,scripts}`, docker-compose.yml, logrotate for `/opt/b2-shopping/logs/*.log`

## Prerequisites

- Existing Contabo VPS (Ubuntu), IP or hostname
- SSH key that can log in as root (or add key via Contabo panel / one-time password)
- Terraform >= 1.0

## Variables

| Variable | Required | Default | Meaning |
|----------|----------|---------|---------|
| `vps_host` | yes | - | VPS IP or hostname |
| `ssh_private_key_path` | yes | - | Path to private key (e.g. `~/.ssh/contabo_vps`) |
| `ssh_user` | no | `root` | SSH user |
| `ssh_port` | no | `22` | SSH port |
| `environment` | no | `production` | Label |
| `app_name` | no | `b2-shopping` | Base path `/opt/<app_name>/` |
| `timezone` | no | `UTC` | `timedatectl set-timezone` |
| `enable_node_exporter` | no | `true` | Install node exporter on 9100 |
| `disable_password_auth` | no | `true` | SSH key-only |

## Quick start

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit: vps_host, ssh_private_key_path
terraform init
terraform plan
terraform apply
```

Then on the VPS: add your `docker-compose.yml` to `/opt/b2-shopping/` and run `docker compose up -d`.

## Flow

1. You run `terraform apply` on your machine.
2. Terraform reads tfvars, SSHs to `vps_host` as `ssh_user` with `ssh_private_key_path`.
3. It uploads `setup.sh` to `/tmp/setup.sh` and runs it with env: `ENVIRONMENT`, `APP_NAME`, `TIMEZONE`, `SSH_PORT`, `ENABLE_NODE_EXPORTER`, `DISABLE_PASSWORD_AUTH`.
4. `setup.sh` runs on the VPS: apt, Docker, Nginx, PgBouncer, UFW, Fail2Ban, dirs, placeholder files, optional node exporter.
5. Terraform removes `/tmp/setup.sh`.

SSH + file + remote-exec only.

## First-time setup (step by step)

1. Get VPS IP and root password (or add SSH key in Contabo).
2. Test SSH: `ssh root@YOUR_VPS_IP`. If key not set, log in with password once and add your public key to `~/.ssh/authorized_keys`.
3. In this directory: `cp terraform.tfvars.example terraform.tfvars`. Set `vps_host` and `ssh_private_key_path`.
4. `terraform init && terraform apply`.
5. Verify: `ssh -i /path/to/key root@YOUR_VPS_IP`, then `docker --version`, `ls /opt/b2-shopping/`, `cat /opt/b2-shopping/config/setup-complete`.

After that, put your real `docker-compose.yml` in `/opt/b2-shopping/` and run `docker compose up -d`.

## Creating a snapshot (image)

Terraform in `image/` creates a Contabo snapshot. Contabo API + VPS instance ID in tfvars.

## Structure

```
contabo/
├── main.tf
├── variables.tf
├── outputs.tf
├── versions.tf
├── setup.sh
├── terraform.tfvars.example
├── README.md
└── image/
    ├── main.tf
    ├── variables.tf
    ├── create_snapshot.sh
    └── terraform.tfvars.example
```

## Re-running setup

Re-run: `terraform taint null_resource.vps_setup` then `terraform apply`.

## Security

terraform.tfvars is gitignored. Dedicated SSH key. `disable_password_auth = true` → key-only SSH.
