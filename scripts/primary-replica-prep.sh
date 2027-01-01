#!/usr/bin/env bash
# One-time setup on the VPS so the Google Cloud copy can follow the main database.
# Safe to run again. Needs REPLICATOR_PASSWORD in /opt/b2-shopping/backup/secrets.env
# and the tunnel's public key in /opt/b2-shopping/backup/tunnel.pub.
set -euo pipefail
. "$(dirname "$0")/backup-lib.sh"

# a login that can only forward to the database port
if ! id replica-tunnel >/dev/null 2>&1; then
  useradd --system --create-home --shell /usr/sbin/nologin replica-tunnel
fi
install -d -m 700 -o replica-tunnel -g replica-tunnel /home/replica-tunnel/.ssh
printf 'restrict,port-forwarding,permitopen="127.0.0.1:5432",command="/bin/false" %s\n' "$(cat "$B/tunnel.pub")" \
  > /home/replica-tunnel/.ssh/authorized_keys
chown replica-tunnel:replica-tunnel /home/replica-tunnel/.ssh/authorized_keys
chmod 600 /home/replica-tunnel/.ssh/authorized_keys
cat > /etc/ssh/sshd_config.d/40-replica-tunnel.conf <<'CONF'
Match User replica-tunnel
    AllowTcpForwarding local
    PermitOpen 127.0.0.1:5432
    PermitListen none
    AllowStreamLocalForwarding no
    PermitTunnel no
    X11Forwarding no
    AllowAgentForwarding no
    PermitTTY no
Match all
CONF
sshd -t || { rm -f /etc/ssh/sshd_config.d/40-replica-tunnel.conf; echo "sshd rejected the tunnel rules" >&2; exit 1; }
systemctl reload ssh

# replication login and slot; the password goes in through a psql variable, never on the command line
docker exec -i -e PW="$REPLICATOR_PASSWORD" postgres sh -c 'psql -X -q -v ON_ERROR_STOP=1 -v pw="$PW" -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select exists(select 1 from pg_roles where rolname = 'replicator') as has \gset
\if :has
  alter role replicator with replication login password :'pw';
\else
  create role replicator with replication login password :'pw';
\endif
-- lets the copy's health check read its own receiver status
grant pg_read_all_stats to replicator;
select pg_create_physical_replication_slot('gcp_replica')
 where not exists (select 1 from pg_replication_slots where slot_name = 'gcp_replica');
SQL

# connections through the tunnel arrive from the Docker network gateway
GW=$(docker network inspect b2-shared-net --format '{{range .IPAM.Config}}{{.Gateway}}{{end}}')
LINE="host replication replicator $GW/32 scram-sha-256"
docker exec postgres sh -c "grep -qxF '$LINE' \"\$PGDATA/pg_hba.conf\" || echo '$LINE' >> \"\$PGDATA/pg_hba.conf\""
docker exec -i postgres sh -c 'psql -X -At -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "select pg_reload_conf()"' >/dev/null
say "replica login, slot and access rule ready ($LINE)"
