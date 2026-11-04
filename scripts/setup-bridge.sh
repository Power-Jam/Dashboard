#!/usr/bin/env bash
# Asks for the TTN login and writes config/bridge.json (readable only by you),
# then regenerates the live dashboard/store configuration for that application.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

echo "Find these in the TTN console: your application > Other integrations > MQTT"
read -rp "Application ID (the part before @ttn, e.g. my-app): " APP_ID
APP_ID="${APP_ID%@ttn}"
[ -n "$APP_ID" ] || { echo "Application ID is empty."; exit 1; }
read -rsp "API key (input is hidden): " API_KEY
echo
[ -n "$API_KEY" ] || { echo "API key is empty."; exit 1; }

# Client IDs must be unique per person, so they include this Pi's hostname.
export APP_ID API_KEY TTN_HOST TTN_PORT BROKER_PORT LOCAL_PREFIX
export CLIENT_SUFFIX="$(hostname)"
export OUT="$CONF/bridge.json"

umask 077
python3 -I - <<'EOF'
import json, os
e = os.environ
user = f"{e['APP_ID']}@ttn"
config = {"bridges": [{
    "name": "ttn",
    "prefix": e["LOCAL_PREFIX"],
    "brokers": [
        {
            "network": {
                "instance_name": "cloud",
                "protocol": "in",
                "in": {"host": e["TTN_HOST"], "port": int(e["TTN_PORT"])},
                "encryption": "tls" if e["TTN_PORT"] == "8883" else "legacy",
                "transport": "stream",
            },
            "mqtt": {
                "client_id": f"pi-bridge-cloud-{e['CLIENT_SUFFIX']}",
                "clean_session": True,
                "username": user,
                "password": e["API_KEY"],
                "loop_prevention": False,
            },
            "topics": [{"topic": f"v3/{user}/devices/+/up", "qos": 0}],
        },
        {
            "network": {
                "instance_name": "local",
                "protocol": "in",
                "in": {"host": "127.0.0.1", "port": int(e["BROKER_PORT"])},
                "encryption": "legacy",
                "transport": "stream",
            },
            "mqtt": {
                "client_id": f"pi-bridge-local-{e['CLIENT_SUFFIX']}",
                "clean_session": True,
                "loop_prevention": False,
            },
            "topics": [],
        },
    ],
}]}
with open(e["OUT"], "w") as f:
    json.dump(config, f, indent=2)
EOF
chmod 600 "$OUT"
echo "Written: $OUT"

bash "$ROOT/scripts/configure-live.sh"
echo "Next: bash scripts/test-ttn-login.sh   (optional), then bash scripts/start-all.sh"
