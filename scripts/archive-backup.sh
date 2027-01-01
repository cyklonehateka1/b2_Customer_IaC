#!/usr/bin/env bash
# pgBackRest base backup for the continuous archive: full on Sunday, differential other days.
# On the VPS: /opt/b2-shopping/scripts/archive-backup.sh, run from /etc/cron.d/b2-offsite
set -euo pipefail
umask 077
. "$(dirname "$0")/backup-lib.sh"

TYPE=diff
[ "$(date -u +%u)" = 7 ] && TYPE=full
trap 'problem base "the $TYPE archive backup failed. Check $B/offsite.log on the server."; exit 1' ERR

docker exec -u postgres postgres pgbackrest --stanza=b2 --type=$TYPE backup
date -u +%s > "$STATE/last-base"
fine base "the archive backup works again."
say "pgbackrest $TYPE backup done"
