#!/usr/bin/env bash
# One-time setup of the live copy on the Google Cloud e2-micro. Safe to run again.
# Expects in /opt/b2-replica: secrets.env, tunnel (private key), known_hosts, age.key,
# postgres-backup/ (the image files) and scripts/.
set -euo pipefail
B=/opt/b2-replica
. "$(dirname "$0")/backup-lib.sh"
PRIMARY=${PRIMARY:-167.86.95.121}
IMAGE=postgres:16.11-alpine3.23
DATA=/var/lib/postgresql/data

apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker.io age rclone ufw >/dev/null
ufw default deny incoming >/dev/null; ufw default allow outgoing >/dev/null
ufw allow OpenSSH >/dev/null; ufw --force enable >/dev/null

# 1 GB of memory, so a little swap
if ! swapon --show | grep -q .; then
  fallocate -l 1G /swapfile && chmod 600 /swapfile && mkswap -q /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

cat > /etc/systemd/system/b2-db-tunnel.service <<UNIT
[Unit]
Description=Tunnel to the main B2 database
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/bin/ssh -N -i $B/tunnel -o UserKnownHostsFile=$B/known_hosts -o StrictHostKeyChecking=yes -o ServerAliveInterval=20 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes -L 127.0.0.1:15432:127.0.0.1:5432 replica-tunnel@$PRIMARY
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now b2-db-tunnel
for i in $(seq 1 15); do (echo > /dev/tcp/127.0.0.1/15432) 2>/dev/null && break; sleep 2; done

docker pull -q $IMAGE >/dev/null
docker build -q -t b2-postgres-backup:16.11 $B/postgres-backup >/dev/null

if ! docker ps -a --format '{{.Names}}' | grep -qx b2-replica; then
  docker volume create b2_replica_data >/dev/null
  # first copy, straight from the main database through the tunnel
  docker run --rm --network host -e PW="$REPLICATOR_PASSWORD" -v b2_replica_data:$DATA $IMAGE sh -euc "
    chown postgres:postgres $DATA; chmod 700 $DATA
    if [ ! -f $DATA/PG_VERSION ]; then
      printf '127.0.0.1:15432:*:replicator:%s\n' \"\$PW\" > /tmp/pgpass; chown postgres /tmp/pgpass; chmod 600 /tmp/pgpass
      su-exec postgres env PGPASSFILE=/tmp/pgpass pg_basebackup -h 127.0.0.1 -p 15432 -U replicator -D $DATA -X stream -S gcp_replica
      cp /tmp/pgpass $DATA/replica.pgpass; chown postgres $DATA/replica.pgpass; chmod 600 $DATA/replica.pgpass
    fi
    cat >> $DATA/postgresql.auto.conf <<CONF
primary_conninfo = 'host=127.0.0.1 port=15432 user=replicator passfile=$DATA/replica.pgpass application_name=gcp_replica'
primary_slot_name = 'gcp_replica'
CONF
    su-exec postgres touch $DATA/standby.signal"
  docker run -d --name b2-replica --restart unless-stopped --network host \
    -v b2_replica_data:$DATA $IMAGE postgres -c listen_addresses=127.0.0.1 -c hot_standby=on >/dev/null
fi

cat > /etc/cron.d/b2-replica <<CRON
*/5 * * * * root $B/scripts/replica-watch.sh >> $B/watch.log 2>&1
0 4 * * 0 root $B/scripts/restore-test.sh >> $B/restore-test.log 2>&1
CRON
say "live copy running; check with: docker logs b2-replica"
