#!/usr/bin/env bash
# =============================================================================
# Gives each API its own database login that can read and write rows but not
# change tables, and moves the owner login to a file only the scripts read.
# Run it on the VPS as root, after deploying backends that ship the scripts
# which read shared/owner.env. Safe to run again: it issues new passwords.
#
#   ./limit-db-access.sh
#
# Each API restarts once. If one does not come back healthy, its old settings
# are restored.
# =============================================================================
set -euo pipefail
umask 077

ROOT="${B2_ROOT:-/opt/b2-shopping}"
OWNER_ENV="$ROOT/shared/owner.env"
BACKUP="$ROOT/backups/db-access-$(date -u +%Y%m%d-%H%M%S)"
APPS=(customer:3000:/health/live vendor:3002:/api/v1/health/live admin:3001:/health/live)

value() { grep -E "^$2=" "$1" | tail -1 | cut -d= -f2-; }
password() { openssl rand -hex 24; }

# set_value FILE KEY VALUE
set_value() {
  local kept
  kept="$(grep -vE "^$2=" "$1")"
  printf '%s\n%s=%s\n' "$kept" "$2" "$3" > "$1"
}

OWNER="$(value "$ROOT/shared/.env" DB_USER)"
DB="$(value "$ROOT/shared/.env" DB_NAME)"
sql() { docker exec -i postgres psql -X -q -v ON_ERROR_STOP=1 -U "$OWNER" -d "$DB" "$@"; }

for app in "${APPS[@]}"; do
  grep -q owner.env "$ROOT/${app%%:*}/scripts/run-migrations.sh" || {
    echo "Deploy the ${app%%:*} backend first: its scripts do not read owner.env yet."
    exit 1
  }
done

mkdir -p "$BACKUP"
cp -p "$ROOT/shared/.env" "$BACKUP/shared.env"
for name in customer vendor admin; do
  cp -p "$ROOT/$name/.env" "$BACKUP/$name.env"
  cp -p "$ROOT/$name/secrets.env" "$BACKUP/$name.secrets.env"
done
echo "Old settings saved in $BACKUP"

sql <<SQL
DO \$\$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'b2_apps') THEN
    CREATE ROLE b2_apps NOLOGIN;
  END IF;
END \$\$;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT CONNECT ON DATABASE "$DB" TO b2_apps;
GRANT USAGE ON SCHEMA public TO b2_apps;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO b2_apps;
GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO b2_apps;
ALTER DEFAULT PRIVILEGES FOR ROLE "$OWNER" IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO b2_apps;
ALTER DEFAULT PRIVILEGES FOR ROLE "$OWNER" IN SCHEMA public
  GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO b2_apps;
SQL

healthy() {
  for _ in $(seq 1 30); do
    curl -fsS -m 3 -o /dev/null "http://127.0.0.1:$1$2" 2>/dev/null && return 0
    sleep 2
  done
  return 1
}

failed=0
for app in "${APPS[@]}"; do
  IFS=: read -r name port path <<< "$app"
  login="b2_${name}_app"
  pass="$(password)"
  sql <<SQL
DO \$\$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '$login') THEN
    CREATE ROLE $login LOGIN IN ROLE b2_apps;
  END IF;
END \$\$;
ALTER ROLE $login PASSWORD '$pass';
SQL
  set_value "$ROOT/$name/.env" DB_USER "$login"
  set_value "$ROOT/$name/secrets.env" DB_PASS "$pass"
  if (cd "$ROOT/$name" && docker compose up -d api) && healthy "$port" "$path"; then
    echo "$name: running as $login"
  else
    echo "$name: did not come back, restoring its old settings"
    cp -p "$BACKUP/$name.env" "$ROOT/$name/.env"
    cp -p "$BACKUP/$name.secrets.env" "$ROOT/$name/secrets.env"
    if [ "$(value "$BACKUP/$name.env" DB_USER)" = "$login" ]; then
      sql <<< "ALTER ROLE $login PASSWORD '$(value "$BACKUP/$name.secrets.env" DB_PASS)';"
    fi
    (cd "$ROOT/$name" && docker compose up -d api) || true
    failed=1
  fi
done

# The owner password only changes once nothing else uses it
if [ "$failed" -eq 0 ]; then
  pass="$(password)"
  printf 'DB_USER=%s\nDB_PASS=%s\n' "$OWNER" "$pass" > "$OWNER_ENV"
  sql <<< "ALTER ROLE \"$OWNER\" PASSWORD '$pass';"
  set_value "$ROOT/shared/.env" DB_PASS "$pass"
  echo "Owner password changed. Migrations and backups read it from $OWNER_ENV"
  echo "Everything works? Then delete $BACKUP, it holds the old password."
else
  echo "Owner password left as it was. Fix the API above and run this again."
  exit 1
fi
