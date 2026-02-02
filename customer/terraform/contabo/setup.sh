#!/bin/bash
set -e
set -o pipefail

ENVIRONMENT="${ENVIRONMENT:-production}"
APP_NAME="${APP_NAME:-b2-shopping}"
TIMEZONE="${TIMEZONE:-UTC}"
SSH_PORT="${SSH_PORT:-22}"
ENABLE_NODE_EXPORTER="${ENABLE_NODE_EXPORTER:-true}"
DISABLE_PASSWORD_AUTH="${DISABLE_PASSWORD_AUTH:-true}"

# Sanitize APP_NAME: only alphanumeric, hyphen, underscore (prevents path traversal)
APP_NAME="${APP_NAME//[^a-zA-Z0-9_-]/}"
[ -z "$APP_NAME" ] && APP_NAME="b2-shopping"

log() { echo "[$(date +%Y-%m-%dT%H:%M:%S)] $*"; }

log "Starting VPS setup for $APP_NAME (environment: $ENVIRONMENT)"

log "Updating system packages..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get upgrade -y -qq

log "Installing essential packages..."
apt-get install -y -qq \
  curl \
  wget \
  git \
  unzip \
  software-properties-common \
  apt-transport-https \
  ca-certificates \
  gnupg \
  lsb-release \
  ufw \
  fail2ban \
  htop \
  vim \
  net-tools \
  jq \
  acl \
  cron \
  logrotate

log "Installing Nginx..."
apt-get install -y -qq nginx

log "Installing PgBouncer..."
apt-get install -y -qq pgbouncer

log "Installing Certbot (Let's Encrypt)..."
apt-get install -y -qq certbot python3-certbot-nginx

log "Installing PostgreSQL client..."
apt-get install -y -qq postgresql-client

log "Installing Redis tools..."
apt-get install -y -qq redis-tools

log "Installing rclone (S3-compatible backup)..."
if ! command -v rclone &>/dev/null; then
  curl -fsSL https://rclone.org/install.sh | bash
else
  log "rclone already installed"
fi

if ! command -v docker &>/dev/null; then
  log "Installing Docker..."
  curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
  sh /tmp/get-docker.sh
  rm /tmp/get-docker.sh
else
  log "Docker already installed"
fi

if ! docker compose version &>/dev/null 2>&1; then
  log "Installing Docker Compose plugin..."
  mkdir -p /usr/local/lib/docker/cli-plugins
  COMPOSE_VERSION=$(curl -fsS https://api.github.com/repos/docker/compose/releases/latest | jq -r .tag_name)
  curl -fsSL "https://github.com/docker/compose/releases/download/${COMPOSE_VERSION}/docker-compose-linux-$(uname -m)" -o /usr/local/lib/docker/cli-plugins/docker-compose
  chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
else
  log "Docker Compose already installed"
fi

usermod -aG docker root 2>/dev/null || true
systemctl enable docker
systemctl start docker

log "Configuring firewall..."
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow "${SSH_PORT}/tcp" comment 'SSH'
ufw allow 80/tcp comment 'HTTP'
ufw allow 443/tcp comment 'HTTPS'
ufw allow from 127.0.0.1 to any port 5432 proto tcp comment 'PostgreSQL local'
ufw allow from 127.0.0.1 to any port 6379 proto tcp comment 'Redis local'
ufw allow from 127.0.0.1 to any port 6432 proto tcp comment 'PgBouncer local'
ufw allow from 127.0.0.1 to any port 9100 proto tcp comment 'Node exporter local'
ufw --force enable

log "Configuring Fail2Ban..."
cat > /etc/fail2ban/jail.local <<FAIL2BAN
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5

[sshd]
enabled = true
port = ${SSH_PORT}
logpath = %(sshd_log)s
maxretry = 3
FAIL2BAN
systemctl enable fail2ban
systemctl restart fail2ban

if [ "$DISABLE_PASSWORD_AUTH" = "true" ]; then
  log "Disabling SSH password authentication..."
  AUTH_KEYS="${HOME:-/root}/.ssh/authorized_keys"
  if [ ! -s "$AUTH_KEYS" ]; then
    log "WARNING: No authorized_keys found at $AUTH_KEYS - skipping password disable to avoid lockout."
  else
    sed -i 's/#*PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
    sed -i 's/#*PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config
    if systemctl is-active --quiet ssh 2>/dev/null; then
      systemctl restart ssh
    else
      systemctl restart sshd
    fi
    log "SSH password auth disabled; key-based only."
  fi
fi

log "Setting timezone to $TIMEZONE..."
timedatectl set-timezone "$TIMEZONE"

log "Creating application directories..."
mkdir -p /opt/"$APP_NAME"/{config,logs,backups,data,nginx/sites-available,nginx/snippets,nginx/ssl,traefik,ssl/certs,scripts}
chmod -R 755 /opt/"$APP_NAME"
setfacl -R -d -m u::rwx,g::rwx,o::rx /opt/"$APP_NAME" 2>/dev/null || true

log "Configuring Nginx..."
mkdir -p /etc/nginx/snippets-app
cat > /etc/nginx/snippets-app/proxy-common.conf <<'NGINX'
proxy_http_version 1.1;
proxy_set_header Host $host;
proxy_set_header X-Real-IP $remote_addr;
proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto $scheme;
proxy_connect_timeout 60s;
proxy_send_timeout 60s;
proxy_read_timeout 60s;
NGINX

cat > /opt/"$APP_NAME"/nginx/sites-available/api <<'NGINX'
# API reverse proxy - point to your backend (e.g. Docker service on 3000)
# Enable: ln -sf /opt/APP_NAME/nginx/sites-available/api /etc/nginx/sites-enabled/
# Replace APP_NAME with actual app_name value
# upstream api_backend {
#     server 127.0.0.1:3000;
#     keepalive 32;
# }
# server {
#     listen 80;
#     server_name api.example.com;
#     location / {
#         proxy_pass http://api_backend;
#         include /etc/nginx/snippets-app/proxy-common.conf;
#     }
#     location /health {
#         proxy_pass http://api_backend;
#         include /etc/nginx/snippets-app/proxy-common.conf;
#     }
# }
NGINX

log "Configuring PgBouncer..."
cat > /etc/pgbouncer/pgbouncer.ini <<'PGBOUNCER'
[databases]
* = host=127.0.0.1 port=5432

[pgbouncer]
listen_addr = 127.0.0.1
listen_port = 6432
auth_type = md5
auth_file = /etc/pgbouncer/userlist.txt
pool_mode = transaction
max_client_conn = 500
default_pool_size = 50
PGBOUNCER
touch /etc/pgbouncer/userlist.txt
chown postgres:postgres /etc/pgbouncer/userlist.txt 2>/dev/null || true
systemctl enable pgbouncer
systemctl stop pgbouncer 2>/dev/null || true

log "Configuring Traefik placeholder..."
cat > /opt/"$APP_NAME"/traefik/traefik.yml <<'TRAEFIK'
# Traefik static config - use when running Traefik in Docker
# api:
#   dashboard: true
# entryPoints:
#   web:
#     address: ":80"
#   websecure:
#     address: ":443"
# providers:
#   docker:
#     endpoint: "unix:///var/run/docker.sock"
#     exposedByDefault: false
TRAEFIK
mkdir -p /opt/"$APP_NAME"/traefik/dynamic

log "Configuring logrotate..."
cat > /etc/logrotate.d/"$APP_NAME" <<LOGROTATE
/opt/$APP_NAME/logs/*.log {
    daily
    rotate 14
    compress
    delaycompress
    missingok
    notifempty
    copytruncate
}
LOGROTATE

log "Creating backup script placeholder..."
cat > /opt/"$APP_NAME"/scripts/backup-db.sh <<'BACKUP'
#!/bin/bash
# Daily DB backup - customize and add to cron (e.g. 0 2 * * *)
# Set: PGDATABASE, PGHOST, PGUSER, RCLONE_REMOTE, RCLONE_PATH
# Example: pg_dump | gzip | rclone rcat remote:backups/db/backup-$(date +%Y%m%d).sql.gz
set -e
# PGDATABASE="${PGDATABASE:-b2_shopping}"
# PGHOST="${PGHOST:-127.0.0.1}"
# BACKUP_DIR="/opt/$APP_NAME/backups"
# mkdir -p "$BACKUP_DIR"
# pg_dump -h "$PGHOST" -U postgres "$PGDATABASE" | gzip > "$BACKUP_DIR/backup-$(date +%Y%m%d-%H%M%S).sql.gz"
# rclone copy "$BACKUP_DIR" remote:backups/ --include "*.sql.gz"
echo "Backup script placeholder - configure PGDATABASE (e.g. b2_shopping), rclone remote, and cron"
BACKUP
chmod +x /opt/"$APP_NAME"/scripts/backup-db.sh

if [ ! -f /opt/"$APP_NAME"/docker-compose.yml ]; then
  cat > /opt/"$APP_NAME"/docker-compose.yml <<'COMPOSE'
version: "3.8"
services:
  placeholder:
    image: hello-world
    restart: "no"
COMPOSE
  log "Created placeholder docker-compose.yml at /opt/$APP_NAME/"
fi

if [ "$ENABLE_NODE_EXPORTER" = "true" ]; then
  if ! systemctl is-active --quiet prometheus-node-exporter 2>/dev/null; then
    log "Installing Prometheus node exporter..."
    NODE_EXPORTER_VERSION="1.7.0"
    NODE_EXPORTER_URL="https://github.com/prometheus/node_exporter/releases/download/v${NODE_EXPORTER_VERSION}/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
    wget -q "$NODE_EXPORTER_URL" -O /tmp/node_exporter.tar.gz || { log "ERROR: Failed to download node_exporter"; exit 1; }
    tar xzf /tmp/node_exporter.tar.gz -C /tmp
    useradd --no-create-home --shell /bin/false prometheus-node-exporter 2>/dev/null || true
    cp /tmp/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64/node_exporter /usr/local/bin/
    chown prometheus-node-exporter:prometheus-node-exporter /usr/local/bin/node_exporter
    rm -rf /tmp/node_exporter.tar.gz /tmp/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64

    cat > /etc/systemd/system/prometheus-node-exporter.service <<'NODEEXP'
[Unit]
Description=Prometheus Node Exporter
After=network.target

[Service]
User=prometheus-node-exporter
Group=prometheus-node-exporter
Type=simple
ExecStart=/usr/local/bin/node_exporter

[Install]
WantedBy=multi-user.target
NODEEXP
    systemctl daemon-reload
    systemctl enable prometheus-node-exporter
    systemctl start prometheus-node-exporter
    log "Node exporter installed (port 9100)"
  else
    log "Node exporter already running"
  fi
fi

log "Applying sysctl tuning..."
SYSCTL_CONF="/etc/sysctl.d/99-app.conf"
if ! grep -q 'net.core.somaxconn' "$SYSCTL_CONF" 2>/dev/null; then
  cat >> "$SYSCTL_CONF" <<'SYSCTL'
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 65535
fs.file-max = 2097152
SYSCTL
  sysctl -p "$SYSCTL_CONF" 2>/dev/null || true
else
  log "sysctl tuning already present"
fi

echo "vps_setup_completed_at=$(date -Iseconds)" > /opt/"$APP_NAME"/config/setup-complete
log "VPS setup completed."
echo "Setup completed at $(date)" >> /var/log/vps-setup.log
