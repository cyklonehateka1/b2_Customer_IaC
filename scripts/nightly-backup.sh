#!/usr/bin/env bash
# Nightly copy of the production database. Keeps 14 days.
# On the VPS: /opt/b2-shopping/scripts/nightly-backup.sh, run from /etc/cron.d/b2-backup
set -euo pipefail
umask 077

DIR=/opt/b2-shopping/backups/nightly
FILE="$DIR/b2-$(date -u +%Y%m%d-%H%M%S).sql.gz"

fail() {
  echo "$(date -u +%FT%TZ) backup failed"
  set -a; . /opt/b2-shopping/customer/.env; . /opt/b2-shopping/customer/secrets.env; set +a
  if [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${TELEGRAM_CHAT_ID:-}" ]; then
    printf 'url = "https://api.telegram.org/bot%s/sendMessage"\ndata = "chat_id=%s&text=B2 nightly database backup failed"\n' \
      "$TELEGRAM_BOT_TOKEN" "$TELEGRAM_CHAT_ID" | curl -fsS -m 20 -o /dev/null -K - || true
  fi
  exit 1
}
trap fail ERR

mkdir -p "$DIR"
docker exec postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --no-owner --no-acl' | gzip > "$FILE"
chmod 600 "$FILE"
[ "$(gunzip -c "$FILE" | tail -20 | grep -c 'dump complete')" -gt 0 ]
find "$DIR" -name 'b2-*.sql.gz' -mtime +14 -delete
echo "$(date -u +%FT%TZ) $(basename "$FILE") $(stat -c %s "$FILE") bytes"
