#!/usr/bin/env bash
# The bridge that carries TTN messages to the local broker. Start the broker first.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

CONFIG="$CONF/bridge.json"
[ -f "$CONFIG" ] || { echo "No config/bridge.json yet. Run: bash scripts/setup-bridge.sh"; exit 1; }

# The admin web interfaces have no password, so they stay off.
ARGS=(bridge --definition "$CONFIG" admin-legacy --disabled admin-tls --disabled)

# TLS (port 8883): trust the Pi's system certificates. Untested.
if [ "$TTN_PORT" = 8883 ]; then
    ARGS+=('ttn+cloud' tls --ca-cert-dir /etc/ssl/certs)
fi

echo "Starting mqttbridge: TTN ($TTN_HOST:$TTN_PORT) -> local broker (port $BROKER_PORT)"
exec mqttbridge "${ARGS[@]}"
