#!/usr/bin/env bash
# =============================================================================
# Gives the discovery service its own database login, which can read the shop's
# tables and owns the discovery schema, and makes the key the customer API uses
# to reach it. Run it on the VPS as root. Safe to run again: it issues a new
# password and key, and restarts both if discovery is already running.
#
#   ./add-discovery-login.sh
# =============================================================================
set -euo pipefail
umask 077

ROOT="${B2_ROOT:-/opt/b2-shopping}"
OWNER_ENV="$ROOT/shared/owner.env"
DIR="$ROOT/discovery"
LOGIN=b2_discovery_app
BACKUP="$ROOT/backups/discovery-login-$(date -u +%Y%m%d-%H%M%S)"

value() { grep -E "^$2=" "$1" | tail -1 | cut -d= -f2-; }

# set_value FILE KEY VALUE
set_value() {
  local kept
  kept="$(grep -vE "^$2=" "$1" || true)"
  printf '%s\n%s=%s\n' "$kept" "$2" "$3" > "$1"
}

OWNER="$(value "$OWNER_ENV" DB_USER)"
DB="$(value "$ROOT/shared/.env" DB_NAME)"
sql() { docker exec -i postgres psql -X -q -v ON_ERROR_STOP=1 -U "$OWNER" -d "$DB" "$@"; }

mkdir -p "$BACKUP" "$DIR"
cp -p "$ROOT/customer/secrets.env" "$BACKUP/customer.secrets.env"
[ -f "$DIR/secrets.env" ] && cp -p "$DIR/secrets.env" "$BACKUP/discovery.secrets.env"
echo "Old settings saved in $BACKUP"

pass="$(openssl rand -hex 24)"
sql <<SQL
DO \$\$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '$LOGIN') THEN
    CREATE ROLE $LOGIN LOGIN;
  END IF;
END \$\$;
ALTER ROLE $LOGIN PASSWORD '$pass';
GRANT CONNECT ON DATABASE "$DB" TO $LOGIN;
GRANT USAGE ON SCHEMA public TO $LOGIN;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO $LOGIN;
ALTER DEFAULT PRIVILEGES FOR ROLE "$OWNER" IN SCHEMA public
  GRANT SELECT ON TABLES TO $LOGIN;
CREATE SCHEMA IF NOT EXISTS discovery AUTHORIZATION $LOGIN;
SQL

key="$(openssl rand -hex 32)"
touch "$DIR/secrets.env"
set_value "$DIR/secrets.env" DB_PASS "$pass"
set_value "$DIR/secrets.env" DISCOVERY_KEY "$key"
set_value "$ROOT/customer/secrets.env" DISCOVERY_KEY "$key"
echo "Discovery login $LOGIN ready; key added for discovery and the customer API."

if docker ps --format '{{.Names}}' | grep -q '^b2-discovery-discovery-1$'; then
  (cd "$DIR" && docker compose up -d --force-recreate discovery)
  (cd "$ROOT/customer" && docker compose up -d --force-recreate api)
  echo "Discovery and the customer API restarted with the new key."
fi
echo "Everything works? Then delete $BACKUP, it holds the old settings."
