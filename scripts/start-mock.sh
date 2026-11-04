#!/usr/bin/env bash
# Starts the MOCK pipeline (no TTN needed) in tmux session "dash":
# a fake TTN broker on 18883 + broker/bridge/store/dashboard using external/mqttdashboard/config.
# Feed it with: bash scripts/publish-mock.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
S=dash
WAIT="; echo '--- exited, press Enter ---'; read"

# Live and mock both use broker port 1883: never run them together.
stop_pipeline || exit 1
tmux new-session -d -s $S -n sim-ttn -c "$APP" "mqttbroker --config-file config/broker.conf in-mqtt local --port 18883 $WAIT"
sleep 2
tmux new-window -t $S -n broker    -c "$APP" "mqttbroker --config-file config/broker.conf $WAIT"
sleep 2
tmux new-window -t $S -n bridge    -c "$APP" "mqttbridge --config-file config/mqttbridge.conf $WAIT"
tmux new-window -t $S -n store     -c "$APP" "mqttstore --config-file config/mqttstore.conf $WAIT"
tmux new-window -t $S -n dashboard -c "$APP" "$BIN --config-file config/mqttclient.local.conf $WAIT"
echo "Started. Attach with: tmux attach -t $S"
