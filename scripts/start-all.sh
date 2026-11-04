#!/usr/bin/env bash
# Starts the live pipeline in tmux session "lora":
#   TTN -> mqttbridge -> mqttbroker -+-> mqttstore -> MariaDB -+
#                                    +-> mqttdashboard <-------+--> browser
#                                    +-> watch (optional)
# Usage: bash scripts/start-all.sh [--no-watch]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

WATCH=1
[ "${1:-}" = "--no-watch" ] && WATCH=0

[ -f "$CONF/bridge.json" ] || { echo "Run: bash scripts/setup-bridge.sh"; exit 1; }
[ -f "$LIVE/mqttstore.conf" ] || bash "$ROOT/scripts/configure-live.sh"
[ -x "$BIN" ] || { echo "Dashboard not built. Run: bash scripts/install-dashboard.sh"; exit 1; }

S=lora
HOLD="; echo '--- exited, press Enter ---'; read"
# Mock and live both use broker port $BROKER_PORT: never run them together.
stop_pipeline

tmux new-session -d -s $S -n broker -c "$ROOT" "bash scripts/start-broker.sh $HOLD"
sleep 2
tmux new-window -t $S -n bridge    -c "$ROOT" "bash scripts/start-bridge.sh $HOLD"
tmux new-window -t $S -n store     -c "$ROOT" "bash scripts/start-store.sh $HOLD"
tmux new-window -t $S -n dashboard -c "$ROOT" "bash scripts/start-dashboard.sh $HOLD"
(( WATCH )) && tmux new-window -t $S -n watch -c "$ROOT" "bash scripts/watch-messages.sh $HOLD"

echo "Started. Attach with: tmux attach -t $S   (Ctrl+B then a window number to switch, Ctrl+B D to detach)"
echo "Stop with: bash scripts/stop-all.sh"
