#!/usr/bin/env bash
# Opens the dev database on localhost:15433. Keep it running while you develop.
set -euo pipefail
KEY="${SSH_KEY_PATH:-$HOME/.ssh/contabo_vps}"
HOST="${VPS_HOST:-167.86.95.121}"
echo "Dev database on 127.0.0.1:15433 (Ctrl+C to stop)"
exec ssh -i "$KEY" -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
  -L 127.0.0.1:15433:127.0.0.1:5433 "root@$HOST"
