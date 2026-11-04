#!/usr/bin/env bash
# Optional: print every TTN message that arrives on the local broker.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

echo "Listening on 127.0.0.1:$BROKER_PORT, topic ${LOCAL_PREFIX}# (Ctrl+C to stop)"
exec mqttcli in-mqtt --disabled=false \
    remote --host 127.0.0.1 --port "$BROKER_PORT" \
    sub --topic "${LOCAL_PREFIX}#"
