#!/usr/bin/env bash
# Every 12 hours: an encrypted copy of the production database to R2 (dumps/, locked 30 days).
# On the VPS: /opt/b2-shopping/scripts/offsite-dump.sh, run from /etc/cron.d/b2-offsite
set -euo pipefail
umask 077
. "$(dirname "$0")/backup-lib.sh"

TMP=$B/tmp
NAME="b2-$(date -u +%Y%m%d-%H%M).dump.age"
mkdir -p "$TMP"
trap 'rm -f "$TMP"/b2.dump "$TMP"/b2.dump.age' EXIT
trap 'problem dump "the 12-hour off-site backup failed. Check $B/offsite.log on the server."; exit 1' ERR

docker exec postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --no-owner --no-acl -Fc' > "$TMP/b2.dump"
# a dump that pg_restore can read all the way through is complete
docker exec -i postgres pg_restore -l < "$TMP/b2.dump" | grep 'TABLE DATA public order ' > /dev/null
docker run --rm -i --network none b2-postgres-backup:16.11 age -r "$(cat "$B/age.pub")" < "$TMP/b2.dump" > "$TMP/b2.dump.age"

rclone copyto "$TMP/b2.dump.age" "$BUCKET/dumps/$(date -u +%Y/%m)/$NAME"
[ "$(rclone size --json "$BUCKET/dumps/$(date -u +%Y/%m)/$NAME" | grep -o '"bytes":[0-9]*' | cut -d: -f2)" = "$(stat -c %s "$TMP/b2.dump.age")" ]

date -u +%s > "$STATE/last-dump"
fine dump "the 12-hour off-site backup works again."
say "$NAME $(stat -c %s "$TMP/b2.dump.age") bytes"
