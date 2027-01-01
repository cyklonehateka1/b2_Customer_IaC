#!/usr/bin/env bash
# Every 5 minutes on Google Cloud: is the live copy running and hearing from the main database?
# This also tells us when the main server itself can't be reached.
set -uo pipefail
B=/opt/b2-replica
. "$(dirname "$0")/backup-lib.sh"

if [ "$(docker inspect -f '{{.State.Running}}' b2-replica 2>/dev/null)" != true ]; then
  problem copy-down "the live copy's database is not running on Google Cloud."
  exit 0
fi
fine copy-down "the live copy's database is running again."

read -r status ago <<<"$(docker exec b2-replica psql -X -At -U replicator -d postgres -c \
  "select status, extract(epoch from now() - last_msg_receipt_time)::int from pg_stat_wal_receiver" | tr '|' ' ')"
if [ "${status:-}" != streaming ] || [ "${ago:-999}" -gt 300 ]; then
  if systemctl is-active -q b2-db-tunnel; then
    problem link "the live copy has not heard from the main database for ${ago:-?}s."
  else
    problem link "the live copy can't reach the main server (tunnel down). Is Contabo up?"
  fi
else
  fine link "the live copy is following the main database again."
fi
