#!/usr/bin/env bash
# The web dashboard (live uplinks plus history from MariaDB).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

[ -x "$BIN" ] || { echo "Dashboard not built. Run: bash scripts/install-dashboard.sh"; exit 1; }
[ -f "$LIVE/mqttclient.conf" ] || { echo "Run: bash scripts/configure-live.sh"; exit 1; }

ip=$(hostname -I | awk '{print $1}')
if [ "$DASHBOARD_HOST" = 127.0.0.1 ]; then
    echo "Dashboard on this Pi only. From your laptop run:"
    echo "  ssh -L $DASHBOARD_PORT:127.0.0.1:$DASHBOARD_PORT $(whoami)@$ip"
    echo "and open http://localhost:$DASHBOARD_PORT"
else
    echo "Dashboard on http://$ip:$DASHBOARD_PORT"
fi
cd "$APP"
exec "$BIN" --config-file "$LIVE/mqttclient.conf"
