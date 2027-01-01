#!/usr/bin/env bash
# Sundays on Google Cloud: prove both kinds of backup can really be restored.
# 1. the newest 12-hour backup from R2, decrypted and loaded into a scratch database
# 2. the continuous archive, restored to its latest change
# Nothing here touches the live copy.
set -euo pipefail
umask 077
B=/opt/b2-replica
. "$(dirname "$0")/backup-lib.sh"
IMAGE=postgres:16.11-alpine3.23
W=$B/restore-work
cleanup() {
  docker rm -f b2-restore-dump b2-restore-archive >/dev/null 2>&1 || true
  docker volume rm b2_restore_archive >/dev/null 2>&1 || true
  rm -rf "$W"
}
trap cleanup EXIT
trap 'problem restore "the weekly restore test failed. Check $B/restore-test.log on Google Cloud."; exit 1' ERR
cleanup; install -d -m 700 "$W"

count() { # container user table
  docker exec "$1" psql -X -At -U "$2" -d restoretest -c "select count(*) from \"$3\""
}

# 1. newest 12-hour backup
newest=$(rclone lsf -R --files-only "$BUCKET/dumps" | sort | tail -1)
[ -n "$newest" ]
stamp=$(basename "$newest" | grep -oE '[0-9]{8}-[0-9]{4}')
age_h=$(( ($(date -u +%s) - $(date -u -d "${stamp:0:8} ${stamp:9:2}:${stamp:11:2}" +%s)) / 3600 ))
[ "$age_h" -le 13 ]
rclone copyto "$BUCKET/dumps/$newest" "$W/b2.dump.age"
age -d -i "$B/age.key" -o "$W/b2.dump" "$W/b2.dump.age"
docker run -d --name b2-restore-dump -e POSTGRES_USER=t -e POSTGRES_PASSWORD=t -e POSTGRES_DB=restoretest $IMAGE >/dev/null
for i in $(seq 1 30); do docker exec b2-restore-dump pg_isready -q -U t -d restoretest && break; sleep 2; done
docker exec -i b2-restore-dump pg_restore -U t -d restoretest --no-owner --no-acl < "$W/b2.dump"
products=$(count b2-restore-dump t products); users=$(count b2-restore-dump t user)
[ "$products" -gt 0 ] && [ "$users" -gt 0 ]

# 2. continuous archive, up to its latest change
docker volume create b2_restore_archive >/dev/null
docker run --rm --env-file "$B/secrets.env" -v b2_restore_archive:/var/lib/postgresql/data b2-postgres-backup:16.11 sh -euc '
  chown postgres:postgres /var/lib/postgresql/data; chmod 700 /var/lib/postgresql/data
  su-exec postgres pgbackrest --stanza=b2 --pg1-path=/var/lib/postgresql/data restore'
docker run -d --name b2-restore-archive --env-file "$B/secrets.env" -v b2_restore_archive:/var/lib/postgresql/data \
  b2-postgres-backup:16.11 postgres -c listen_addresses='' -c archive_mode=off >/dev/null
# wait until recovery has finished and the database accepts writes
for i in $(seq 1 90); do
  [ "$(docker exec b2-restore-archive sh -c 'psql -X -At -U replicator -d postgres -c "select pg_is_in_recovery()"' 2>/dev/null)" = f ] && break
  sleep 2
done
q() { docker exec b2-restore-archive psql -X -At -U "$1" -d "$2" -c "$3"; }
su=$(q replicator postgres "select rolname from pg_roles where rolsuper order by oid limit 1")
db=$(q "$su" postgres "select datname from pg_database where datname like 'b2_%' order by datname limit 1")
[ -n "$db" ]
aproducts=$(q "$su" "$db" "select count(*) from products")
[ "$aproducts" -gt 0 ]

date -u +%s > "$STATE/last-restore-test"
fine restore "the weekly restore test works again."
telegram "B2 backups: weekly restore test passed. 12-hour backup from ${age_h}h ago restored ($products products, $users users). Continuous archive restored to its latest change ($aproducts products)."
say "restore test passed: dump $newest, archive ok"
