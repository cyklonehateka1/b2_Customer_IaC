#!/bin/bash
set -e

CONTABO_TOKEN_URL="https://auth.contabo.com/auth/realms/contabo/protocol/openid-connect/token"
CONTABO_API_BASE="https://api.contabo.com"

INSTANCE_ID="${CONTABO_INSTANCE_ID}"
SNAPSHOT_NAME="${SNAPSHOT_NAME:-b2-shopping-snapshot}"
SNAPSHOT_DESCRIPTION="${SNAPSHOT_DESCRIPTION:-Created by Terraform}"

if [ -z "$CONTABO_CLIENT_ID" ] || [ -z "$CONTABO_CLIENT_SECRET" ]; then
  echo "ERROR: CONTABO_CLIENT_ID and CONTABO_CLIENT_SECRET must be set"
  exit 1
fi

if [ -z "$INSTANCE_ID" ]; then
  echo "ERROR: CONTABO_INSTANCE_ID must be set"
  exit 1
fi

echo "Getting OAuth token..."
TOKEN_RESPONSE=$(curl -s -X POST "$CONTABO_TOKEN_URL" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials" \
  -d "client_id=$CONTABO_CLIENT_ID" \
  -d "client_secret=$CONTABO_CLIENT_SECRET")

ACCESS_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.access_token')
if [ -z "$ACCESS_TOKEN" ] || [ "$ACCESS_TOKEN" = "null" ]; then
  echo "ERROR: Failed to get access token. Response: $TOKEN_RESPONSE"
  exit 1
fi

echo "Creating snapshot for instance $INSTANCE_ID..."
SNAPSHOT_JSON=$(cat <<EOF
{
  "name": "$SNAPSHOT_NAME",
  "description": "$SNAPSHOT_DESCRIPTION"
}
EOF
)

RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
  "$CONTABO_API_BASE/v1/compute/instances/$INSTANCE_ID/snapshots" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "$SNAPSHOT_JSON")

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | sed '$d')

if [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 300 ]; then
  echo "Snapshot created (HTTP $HTTP_CODE)"
  echo "$BODY" | jq '.' 2>/dev/null || echo "$BODY"
else
  echo "ERROR: Snapshot creation failed (HTTP $HTTP_CODE)"
  echo "$BODY" | jq '.' 2>/dev/null || echo "$BODY"
  exit 1
fi
