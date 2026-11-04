# LoRaWAN Pi: TTN bridge + broker + dashboard

One folder for the whole pipeline on the Raspberry Pi. It merges the old `mqtt-broker-pi`
(broker, TTN bridge, message watcher) and `lorawan-dashboard` (mqttdashboard + mqttstore + mock data).

```text
Device -LoRa-> gateway -> TTN --MQTT--> mqttbridge -> mqttbroker -+-> mqttstore -> MariaDB -+
                                                                  +-> mqttdashboard <--------+--> browser
                                                                  +-> watch-messages (optional)
```

## Layout

| Path | What it is |
|---|---|
| `scripts/install.sh` | One-time install: system packages, SNode.C/MQTTSuite (only if missing), builds the dashboard |
| `scripts/install-dashboard.sh` | Builds `external/mqttdashboard` into `build/mqttdashboard` (`--schema` creates the DB tables) |
| `scripts/setup-bridge.sh` | Asks for TTN app ID + API key, writes `config/bridge.json`, then runs `configure-live.sh` |
| `scripts/configure-live.sh` | Writes `config/live/*` so store + dashboard follow your TTN app |
| `scripts/test-ttn-login.sh` | Tests the TTN login directly with `mosquitto_sub` |
| `scripts/start-all.sh` | Starts everything in tmux session `lora` (`--no-watch` skips the watcher) |
| `scripts/stop-all.sh` | Stops the live and mock sessions |
| `scripts/start-broker.sh`, `start-bridge.sh`, `start-store.sh`, `start-dashboard.sh`, `watch-messages.sh` | The individual parts, if you want separate terminals |
| `scripts/start-mock.sh`, `publish-mock.sh` | Mock pipeline with fake TTN data (tmux session `dash`) |
| `config/settings.env` | Ports, hosts, TTN server |
| `config/bridge.json` | TTN login. Contains your API key: never share or commit it |
| `config/live/` | Generated; contains database passwords |
| `external/mqttdashboard` | Dashboard source, mock fixtures, mock configs, SQL schema |
| `external/snode.c`, `external/mqttsuite` | Sources, only needed if SNode.C/MQTTSuite must be rebuilt |
| `ttn-payload-formatter.js` | Paste into TTN (Payload formatters > Uplink); the dashboard needs `decoded_payload` |

## First time (on the Pi)

```bash
cd ~/lorawan-pi
bash scripts/install.sh          # add --schema on a fresh Pi without the database
bash scripts/configure-live.sh   # bridge.json is already here; run setup-bridge.sh for a new app/key
bash scripts/start-all.sh
tmux attach -t lora
```

Open the dashboard from your laptop through an SSH tunnel:

```bash
ssh -L 18080:127.0.0.1:18080 student@<pi-ip>
```

and browse to http://localhost:18080 (check: `curl http://127.0.0.1:18080/api/status` on the Pi).

## Mock mode (no TTN needed)

```bash
bash scripts/start-mock.sh
bash scripts/publish-mock.sh
```

Mock and live both use broker port 1883, so each start script stops the other one first.
They share the same MariaDB table; mock rows have application `mock-lab`.

## Notes

- Messages arrive locally on `ttn/v3/<app-id>@ttn/devices/<device-id>/up`.
- The dashboard needs `f_cnt`, which TTN leaves out when it is 0 (first uplink after a join). Keep the device joined.
- TTN only delivers with QoS 0: messages sent while the bridge is off are lost.
- `mqttbroker` does not check passwords; with `BROKER_HOST=0.0.0.0` keep it on a private network.
- Do not set `DASHBOARD_HOST=0.0.0.0` on an untrusted network: the dashboard's file server can expose
  files the process can read (including `config/bridge.json`). Run `configure-live.sh` after changing it.
- Changing `settings.env`: run `bash scripts/configure-live.sh` (and `setup-bridge.sh` for TTN/port changes).
