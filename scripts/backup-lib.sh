# Shared by the off-site backup scripts. Sourced, not run.
# Keys live in $B/secrets.env, root only: /opt/b2-shopping/backup on the VPS, /opt/b2-replica on Google Cloud.
B=${B:-/opt/b2-shopping/backup}
STATE=$B/state
mkdir -p "$STATE"

set -a; . "$B/secrets.env"; set +a

# rclone remote "r2" from the same keys pgBackRest uses
export RCLONE_CONFIG_R2_TYPE=s3
export RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ACCESS_KEY_ID="$PGBACKREST_REPO1_S3_KEY"
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$PGBACKREST_REPO1_S3_KEY_SECRET"
export RCLONE_CONFIG_R2_ENDPOINT="https://$PGBACKREST_REPO1_S3_ENDPOINT"
export RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true
BUCKET=r2:b2-db-backups

say() { echo "$(date -u +%FT%TZ) $*"; }

# Telegram. The Google server has its own keys; the VPS uses the nightly backup's bot.
telegram() {
  local token=${TELEGRAM_BOT_TOKEN:-} chat=${TELEGRAM_CHAT_ID:-}
  if [ -z "$token" ] && [ -f /opt/b2-shopping/customer/secrets.env ]; then
    token=$( (set -a; . /opt/b2-shopping/customer/.env; . /opt/b2-shopping/customer/secrets.env; echo "${TELEGRAM_BOT_TOKEN:-}") 2>/dev/null )
    chat=$( (set -a; . /opt/b2-shopping/customer/.env; . /opt/b2-shopping/customer/secrets.env; echo "${TELEGRAM_CHAT_ID:-}") 2>/dev/null )
  fi
  [ -n "$token" ] && [ -n "$chat" ] || return 0
  printf 'url = "https://api.telegram.org/bot%s/sendMessage"\ndata = "chat_id=%s&text=%s"\n' "$token" "$chat" "$1" \
    | curl -fsS -m 20 -o /dev/null -K - || true
}

# Alert once when a check goes wrong, again every 6 hours while it stays wrong,
# and once when it is fine again.
problem() {
  local key=$1 text=$2 f="$STATE/alert-$1"
  if [ ! -f "$f" ] || [ -n "$(find "$f" -mmin +360)" ]; then
    telegram "B2 backups: $text"
    touch "$f"
  fi
  say "PROBLEM $key: $text"
}
fine() {
  local key=$1 text=$2 f="$STATE/alert-$1"
  if [ -f "$f" ]; then
    rm -f "$f"
    telegram "B2 backups: $text"
  fi
}
