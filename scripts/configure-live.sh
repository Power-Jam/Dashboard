#!/usr/bin/env bash
# Writes config/live/* so mqttstore and the dashboard follow the real TTN application
# from config/bridge.json instead of the mock "mock-lab" application.
#
# Database settings (socket, users, passwords) are taken from the working mock configs in
# external/mqttdashboard/config (dashboard.local.json, mqttstore.conf), so live and mock
# share the same MariaDB database. Safe to run again at any time.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

[ -f "$CONF/bridge.json" ] || { echo "No config/bridge.json yet. Run: bash scripts/setup-bridge.sh"; exit 1; }
for f in dashboard.local.json mqttclient.local.conf mqttstore.conf projections.json; do
    [ -f "$APP/config/$f" ] || { echo "Missing $APP/config/$f. Run: bash scripts/install-dashboard.sh"; exit 1; }
done

mkdir -p "$LIVE"
chmod 700 "$LIVE"
umask 077
export APP LIVE CONF BROKER_PORT DASHBOARD_HOST DASHBOARD_PORT
export CLIENT_SUFFIX="$(hostname)"

python3 -I - <<'EOF'
import json, os, re

e = os.environ
app, live, conf = e["APP"], e["LIVE"], e["CONF"]

bridge = json.load(open(f"{conf}/bridge.json"))["bridges"][0]
cloud = bridge["brokers"][0]
remote_topic = cloud["topics"][0]["topic"]            # v3/<app>@ttn/devices/+/up
topic = bridge.get("prefix", "") + remote_topic       # as it appears on the local broker
app_id = cloud["mqtt"]["username"].split("@")[0]


def set_key(lines, section, key, value):
    """Set key = value inside [section] (None = top level) of a simple SNode.C .conf file."""
    out, cur, done = [], None, False
    for line in lines:
        s = line.strip()
        if s.startswith("["):
            if cur == section and not done:
                out.append(f"{key} = {value}")
                done = True
            cur = s.strip("[]")
        elif cur == section and not done and re.match(rf"{re.escape(key)}\s*=", s):
            out.append(f"{key} = {value}")
            done = True
            continue
        out.append(line)
    if not done:
        if cur != section and section is not None:
            out.append(f"[{section}]")
        out.append(f"{key} = {value}")
    return out


def edit_conf(src, dst, changes):
    lines = open(src).read().splitlines()
    for section, key, value in changes:
        lines = set_key(lines, section, key, value)
    with open(dst, "w") as f:
        f.write("\n".join(lines) + "\n")


q = json.dumps  # quote a string value

# Dashboard settings (JSON)
dash = json.load(open(f"{app}/config/dashboard.local.json"))
dash["topic"] = topic
dash["client_id"] = f"live-dashboard-{e['CLIENT_SUFFIX']}"
dash["web_root"] = f"{app}/web"                       # absolute: resolved next to this file otherwise
json.dump(dash, open(f"{live}/dashboard.json", "w"), indent=2)

# Dashboard process (web + MQTT)
edit_conf(f"{app}/config/mqttclient.local.conf", f"{live}/mqttclient.conf", [
    (None, "settings", q(f"{live}/dashboard.json")),
    ("web.local", "host", q(e["DASHBOARD_HOST"])),
    ("web.local", "port", e["DASHBOARD_PORT"]),
    ("mqtt.remote", "port", e["BROKER_PORT"]),
])

# Store projection: which topic goes into the ttn_uplinks table
proj = json.load(open(f"{app}/config/projections.json"))
for p in proj["projections"]:
    p["name"] = "live_ttn_uplinks"
    p["topic"] = topic
json.dump(proj, open(f"{live}/projections.json", "w"), indent=2)

# mqttstore
edit_conf(f"{app}/config/mqttstore.conf", f"{live}/mqttstore.conf", [
    ("in-mqtt.remote", "port", e["BROKER_PORT"]),
    ("in-mqtt.session", "client-id", q(f"live-store-{e['CLIENT_SUFFIX']}")),
    ("in-mqtt.sub", "topic", q(topic)),
    ("in-mqtt.db.storage", "projection-file", q(f"{live}/projections.json")),
])

print(f"TTN application : {app_id}")
print(f"Local topic     : {topic}")
print(f"Dashboard       : http://{e['DASHBOARD_HOST']}:{e['DASHBOARD_PORT']}")
print(f"Written         : {live}/{{dashboard.json,mqttclient.conf,mqttstore.conf,projections.json}}")
EOF
chmod 600 "$LIVE"/*
