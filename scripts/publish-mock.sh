#!/usr/bin/env bash
# Publishes every mock uplink fixture to the simulated TTN broker (default 127.0.0.1:18883).
# Usage: scripts/publish-mock.sh [PORT]
#
# Each message is re-stamped before sending:
#   uplink_message.f_cnt -> current epoch milliseconds (unique per message)
#   received_at          -> current UTC time
# Without this, re-running the script is rejected by the UNIQUE key on
# ttn_uplinks (application, device, session, frame_counter, fport) and the
# fixed fixture timestamps fall outside the dashboard's 12-minute chart window.
set -uo pipefail

PORT="${1:-18883}"
MOCK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)/external/mqttdashboard/mock"
cd "$MOCK" || exit 1

restamp() {
  python3 -I -c '
import json, sys, time, datetime
d = json.load(open(sys.argv[1]))
now = time.time()
d["uplink_message"]["f_cnt"] = int(now * 1000)
d["received_at"] = datetime.datetime.fromtimestamp(now, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"
print(json.dumps(d))' "$1"
}

for f in solar-*.json fport-*.json climate-device.json energy-device.json; do
  dev=$(grep -oP '"device_id"\s*:\s*"\K[^"]*' "$f" | head -1)
  topic="v3/mock-lab@ttn/devices/$dev/up"
  msg="$(restamp "$f")" || { echo "FAIL  $f (could not re-stamp)"; continue; }
  if mqttcli --config-file /dev/null --log-level 2 \
       in-mqtt --disabled=false remote --host 127.0.0.1 --port "$PORT" \
       pub --topic "$topic" --message "$msg" socket --reconnect=false; then
    echo "OK    $f -> $topic"
  else
    echo "FAIL  $f -> $topic (exit $?)"
  fi
  sleep 0.5
done
