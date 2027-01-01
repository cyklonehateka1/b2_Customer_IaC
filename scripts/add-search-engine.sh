#!/usr/bin/env bash
# =============================================================================
# Secrets for the search engine (Meilisearch) and for the admin and supplier
# APIs to reach the discovery service. Run it on the VPS as root, before the
# release that brings the search engine. Prints no secret.
#
#   ./add-search-engine.sh
#
# - discovery/meili.env gets a master key, shared by discovery and Meilisearch.
#   Kept as it is if it already exists.
# - admin/secrets.env and vendor/secrets.env get the DISCOVERY_KEY discovery
#   already uses.
# =============================================================================
set -euo pipefail
umask 077

ROOT="${B2_ROOT:-/opt/b2-shopping}"
DIR="$ROOT/discovery"
BACKUP="$ROOT/backups/search-engine-$(date -u +%Y%m%d-%H%M%S)"

value() { grep -E "^$2=" "$1" | tail -1 | cut -d= -f2-; }

# set_value FILE KEY VALUE
set_value() {
  local kept
  kept="$(grep -vE "^$2=" "$1" || true)"
  printf '%s\n%s=%s\n' "$kept" "$2" "$3" > "$1"
}

key="$(value "$DIR/secrets.env" DISCOVERY_KEY || true)"
if [ -z "$key" ]; then
  echo "discovery/secrets.env has no DISCOVERY_KEY. Run add-discovery-login.sh first." >&2
  exit 1
fi

mkdir -p "$BACKUP"
for app in admin vendor; do
  cp -p "$ROOT/$app/secrets.env" "$BACKUP/$app.secrets.env"
done
[ -f "$DIR/meili.env" ] && cp -p "$DIR/meili.env" "$BACKUP/discovery.meili.env"
echo "Old settings saved in $BACKUP"

if [ -s "$DIR/meili.env" ] && [ -n "$(value "$DIR/meili.env" MEILI_MASTER_KEY || true)" ]; then
  echo "Search engine key already there, kept."
else
  printf 'MEILI_MASTER_KEY=%s\n' "$(openssl rand -hex 32)" > "$DIR/meili.env"
  echo "Search engine key made in discovery/meili.env."
fi
chmod 600 "$DIR/meili.env"

for app in admin vendor; do
  set_value "$ROOT/$app/secrets.env" DISCOVERY_KEY "$key"
done
echo "Discovery key added for the admin and supplier APIs."
echo "Everything works after the release? Then delete $BACKUP, it holds the old settings."
