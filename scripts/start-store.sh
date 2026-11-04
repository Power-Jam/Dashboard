#!/usr/bin/env bash
# mqttstore: saves every uplink from the local broker in MariaDB (the dashboard's history).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

[ -f "$LIVE/mqttstore.conf" ] || { echo "Run: bash scripts/configure-live.sh"; exit 1; }
cd "$APP"
echo "Starting mqttstore (Ctrl+C to stop)"
exec mqttstore --config-file "$LIVE/mqttstore.conf"
