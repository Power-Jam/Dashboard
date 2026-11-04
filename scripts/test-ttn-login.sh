#!/usr/bin/env bash
# Check the TTN login directly with mosquitto_sub, before using the bridge.
# Prints each uplink from your devices. Stop with Ctrl+C.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
CONFIG="$CONF/bridge.json"
[ -f "$CONFIG" ] || { echo "No config/bridge.json yet. Run: bash scripts/setup-bridge.sh"; exit 1; }

# Read the login from bridge.json so the key is never typed on the command line.
read -r HOST PORT USERNAME TOPIC < <(python3 - "$CONFIG" <<'EOF'
import json, sys
cloud = json.load(open(sys.argv[1]))["bridges"][0]["brokers"][0]
print(cloud["network"]["in"]["host"], cloud["network"]["in"]["port"],
      cloud["mqtt"]["username"], cloud["topics"][0]["topic"])
EOF
)
PASSWORD=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["bridges"][0]["brokers"][0]["mqtt"]["password"])' "$CONFIG")

TLS_ARGS=()
[ "$PORT" = 8883 ] && TLS_ARGS=(--capath /etc/ssl/certs)

echo "Connecting to $HOST:$PORT as $USERNAME, topic $TOPIC"
echo "Waiting for a message from your device (Ctrl+C to stop)..."
mosquitto_sub -h "$HOST" -p "$PORT" "${TLS_ARGS[@]}" \
    -i "pi-test-$(hostname)" -u "$USERNAME" -P "$PASSWORD" \
    -t "$TOPIC" -v
