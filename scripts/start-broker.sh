#!/usr/bin/env bash
# The local MQTT broker. Uses the dashboard's broker.conf (HTTP/TLS/IPv6/unix listeners off).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

echo "Starting mqttbroker on $BROKER_HOST:$BROKER_PORT (Ctrl+C to stop)"
exec mqttbroker --config-file "$APP/config/broker.conf" \
    in-mqtt local --host "$BROKER_HOST" --port "$BROKER_PORT"
