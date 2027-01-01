#!/usr/bin/env bash
# Every 5 minutes: are the off-site backups, the archive and the live copy all keeping up?
# On the VPS: /opt/b2-shopping/scripts/backup-watch.sh, run from /etc/cron.d/b2-offsite
# Turn checks on or off in /opt/b2-shopping/backup/watch.conf (CHECK_DUMPS, CHECK_ARCHIVE, CHECK_REPLICA).
set -uo pipefail
. "$(dirname "$0")/backup-lib.sh"
CHECK_DUMPS=1 CHECK_ARCHIVE=0 CHECK_REPLICA=0
[ -f "$B/watch.conf" ] && . "$B/watch.conf"

now=$(date -u +%s)
sql() { docker exec -i postgres sh -c 'psql -X -At -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<<"$1"; }

if [ "$CHECK_DUMPS" = 1 ]; then
  last=$(cat "$STATE/last-dump" 2>/dev/null || echo 0)
  if [ $((now - last)) -gt $((13 * 3600)) ]; then
    problem dump-late "no 12-hour off-site backup has finished in the last 13 hours."
  else
    fine dump-late "12-hour off-site backups are on time again."
  fi
fi

if [ "$CHECK_ARCHIVE" = 1 ]; then
  # seconds since the last archived change, and whether the last attempt failed
  read -r ago failing <<<"$(sql "select coalesce(extract(epoch from now() - last_archived_time)::int, 999999),
    coalesce(last_failed_time > last_archived_time, false) from pg_stat_archiver" | tr '|' ' ')"
  if [ -z "${ago:-}" ] || [ "$ago" -gt 600 ] || [ "$failing" = t ]; then
    problem archive "changes are not reaching the off-site archive (last sent ${ago:-?}s ago)."
  else
    fine archive "the off-site archive is receiving changes again."
  fi
  last=$(cat "$STATE/last-base" 2>/dev/null || echo 0)
  if [ $((now - last)) -gt $((26 * 3600)) ]; then
    problem base-late "no archive base backup has finished in the last 26 hours."
  else
    fine base-late "archive base backups are on time again."
  fi
fi

if [ "$CHECK_REPLICA" = 1 ]; then
  lag=$(sql "select coalesce(extract(epoch from replay_lag)::int, 0) from pg_stat_replication
    where application_name = 'gcp_replica' and state = 'streaming'")
  if [ -z "$lag" ]; then
    problem replica "the live copy on Google Cloud is not connected."
  elif [ "$lag" -gt 300 ]; then
    problem replica "the live copy on Google Cloud is ${lag}s behind."
  else
    fine replica "the live copy on Google Cloud is in step again."
  fi
fi
