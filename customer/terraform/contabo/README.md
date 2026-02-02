# B2 Shopping - Contabo (Existing VPS)

Terraform configures your **existing** Contabo VPS (12GB Ubuntu) for the B2 Shopping platform. It does not provision a new server; it connects via SSH and runs a full setup so the box is ready for deployment.

## What Gets Configured

**System**
- System update, essential packages (curl, wget, git, jq, cron, logrotate, etc.)
- Timezone (default UTC)
- Sysctl tuning (somaxconn, file-max)
- SSH key-only (optional, default on)

**Containers**
- **Docker** and **Docker Compose** (plugin)

**Reverse proxy / API gateway**
- **Nginx** – installed, snippet dir `/etc/nginx/snippets-app/`, sample API proxy in `/opt/b2-shopping/nginx/sites-available/api` (enable via symlink to sites-enabled)
- **Traefik** – config dir `/opt/b2-shopping/traefik/` with sample `traefik.yml` (use when running Traefik in Docker)

**Database**
- **PostgreSQL client** (psql)
- **PgBouncer** – installed, config in `/etc/pgbouncer/pgbouncer.ini`, not started until you set `userlist.txt` and DB credentials

**Cache / queues**
- **Redis tools** (redis-cli)

**Backups**
- **rclone** – for S3-compatible backup upload
- **Backup script** – `/opt/b2-shopping/scripts/backup-db.sh` (placeholder; set PGDATABASE to `b2_shopping`, rclone remote, and cron)

**TLS**
- **Certbot** (Let's Encrypt) and **python3-certbot-nginx**

**Security**
- **UFW** – SSH, 80, 443; PostgreSQL (5432), Redis (6379), PgBouncer (6432), node exporter (9100) localhost-only
- **Fail2Ban** for SSH

**Monitoring**
- **Prometheus node exporter** (port 9100, localhost-only)

**App layout**
- `/opt/b2-shopping/{config,logs,backups,data,nginx,traefik,ssl/certs,scripts}`
- Placeholder **docker-compose.yml** at `/opt/b2-shopping/`
- **Logrotate** for `/opt/b2-shopping/logs/*.log`

After `terraform apply`, SSH in and deploy (e.g. add your docker-compose stack and start services).

## Prerequisites

1. **Existing Contabo VPS** (12GB, Ubuntu) with its **IP or hostname**
2. **SSH key** that you used when you first logged in
3. **Terraform** >= 1.0

## Quick Start

1. **Copy and edit variables:**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit: vps_host (your VPS IP), ssh_private_key_path
   ```

2. **Apply:**
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

3. **Deploy your app:**
   ```bash
   ssh -i /path/to/key root@YOUR_VPS_IP
   cd /opt/b2-shopping
   # Add your real docker-compose.yml (PostgreSQL, Redis, backend, etc.) and run:
   docker compose up -d
   ```

## Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `vps_host` | IP or hostname of your VPS | (required) |
| `ssh_user` | SSH user | `root` |
| `ssh_private_key_path` | Path to SSH private key | (required) |
| `ssh_port` | SSH port | `22` |
| `environment` | Environment name | `production` |
| `app_name` | App name (used for paths, e.g. /opt/b2-shopping) | `b2-shopping` |
| `timezone` | Server timezone | `UTC` |
| `enable_node_exporter` | Install node exporter | `true` |
| `disable_password_auth` | SSH key-only | `true` |

## Creating an Image from This VPS

After you have deployed and everything is running, you can create a snapshot (golden image) with the separate Terraform in **`image/`**:

```bash
cd image
cp terraform.tfvars.example terraform.tfvars
# Set contabo_client_id, contabo_client_secret, instance_id (from Contabo dashboard)
terraform init && terraform apply
```

See `image/README.md` for details.

## Structure

```
customer/terraform/contabo/
├── main.tf              # null_resource + SSH connection + file + remote-exec
├── variables.tf
├── outputs.tf
├── versions.tf
├── setup.sh             # Full setup script (uploaded and run on VPS)
├── terraform.tfvars.example
├── README.md            # This file
└── image/               # Create snapshot from existing VPS (with deployments)
    ├── main.tf
    ├── variables.tf
    ├── create_snapshot.sh
    ├── terraform.tfvars.example
    └── README.md
```

## Re-running Setup

Setup is idempotent where possible. To re-run (e.g. after changing `setup.sh`):

- Change a variable or taint the resource: `terraform taint null_resource.vps_setup`
- Then: `terraform apply`

## Security

- `terraform.tfvars` is in `.gitignore`; do not commit secrets or your VPS IP.
- Use a dedicated SSH key for this VPS.
- With `disable_password_auth = true`, only key-based SSH is allowed after setup.
