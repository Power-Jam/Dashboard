#!/usr/bin/env bash
# Builds and configures MQTTDashboard following external/mqttdashboard/deploy/README.md,
# adapted to this repo's layout:
#   source : external/mqttdashboard   (the "checkout" / application directory)
#   build  : build/mqttdashboard
#   SNode.C / MQTTSuite already installed (default prefix /usr/local)
#
# Usage: scripts/install-dashboard.sh [--schema] [--systemd] [--prefix PATH]
#   --schema   run sql/schema.sql with `sudo mariadb` (safe: CREATE ... IF NOT EXISTS)
#   --systemd  install + enable mqttdashboard.service (runs as the current user)
#   --prefix   extra CMAKE_PREFIX_PATH if SNode.C is installed in a custom prefix
# Run it ON THE PI, as the user who will run the dashboard.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SRC="$ROOT/external/mqttdashboard"
BUILD="$ROOT/build/mqttdashboard"
BIN="$BUILD/mqttdashboard"

DO_SCHEMA=0; DO_SYSTEMD=0; PREFIX=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --schema)  DO_SCHEMA=1 ;;
    --systemd) DO_SYSTEMD=1 ;;
    --prefix)  PREFIX="$2"; shift ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

say() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# --- 0. Prerequisites -------------------------------------------------------
say "Checking prerequisites"
[[ -f "$SRC/CMakeLists.txt" ]] || die "mqttdashboard source not found at $SRC"
for t in git cmake c++; do command -v "$t" >/dev/null || die "'$t' not installed"; done
[[ -f /usr/include/nlohmann/json.hpp ]] || die "nlohmann JSON headers missing (sudo apt install nlohmann-json3-dev)"
for t in mqttbroker mqttbridge mqttstore; do
  command -v "$t" >/dev/null || echo "  warning: '$t' not on PATH (needed for the pipeline, not for the build)"
done

# --- 1. Inja submodule + build ---------------------------------------------
say "Initialising Inja submodule"
git -C "$SRC" submodule update --init checkouts/inja

say "Configuring (Release) -> $BUILD"
CMAKE_ARGS=(-S "$SRC" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF)
[[ -n "$PREFIX" ]] && CMAKE_ARGS+=(-DCMAKE_PREFIX_PATH="$PREFIX")
cmake "${CMAKE_ARGS[@]}"

say "Building"
cmake --build "$BUILD" --parallel "$(nproc 2>/dev/null || echo 2)"
[[ -x "$BIN" ]] || die "build finished but $BIN not found"

# --- 2. Database schema (optional) -----------------------------------------
if (( DO_SCHEMA )); then
  say "Applying sql/schema.sql (does not drop tables or reset passwords)"
  sudo mariadb < "$SRC/sql/schema.sql"
fi

# --- 3. Local configuration (never overwrites existing files) --------------
say "Preparing local config files"
cd "$SRC"
if [[ ! -f config/dashboard.local.json ]]; then
  cp config/dashboard.json config/dashboard.local.json
  SOCK="$(sudo mariadb --batch --skip-column-names -e "SHOW VARIABLES LIKE 'socket';" 2>/dev/null | awk '{print $2}' || true)"
  SOCK="${SOCK:-/run/mysqld/mysqld.sock}"
  sed -i -e "s|\"socket\": \"[^\"]*\"|\"socket\": \"$SOCK\"|" \
         -e 's|"client_id": "[^"]*"|"client_id": "raspi-dashboard"|' config/dashboard.local.json
  echo "  created config/dashboard.local.json (socket=$SOCK) - set the DB password!"
else
  echo "  keeping existing config/dashboard.local.json"
fi
if [[ ! -f config/mqttclient.local.conf ]]; then
  cp config/mqttclient.conf config/mqttclient.local.conf
  sed -i -e 's|^settings = .*|settings = "config/dashboard.local.json"|' \
         -e '/^\[web.local\]/,/^\[/ s|^port = .*|port = 18080|' config/mqttclient.local.conf
  echo "  created config/mqttclient.local.conf (web port 18080)"
else
  echo "  keeping existing config/mqttclient.local.conf"
fi
chmod 600 config/dashboard.local.json config/mqttclient.local.conf

# --- 5. systemd (optional) --------------------------------------------------
if (( DO_SYSTEMD )); then
  say "Installing /etc/systemd/system/mqttdashboard.service"
  sudo tee /etc/systemd/system/mqttdashboard.service >/dev/null <<EOF_UNIT
[Unit]
Description=MQTTDashboard web and SSE service
Wants=network-online.target
After=network-online.target mariadb.service

[Service]
Type=simple
User=$(id -un)
WorkingDirectory=${SRC}
ExecStart="${BIN}" --config-file "${SRC}/config/mqttclient.local.conf" --settings "${SRC}/config/dashboard.local.json"
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF_UNIT
  sudo systemctl daemon-reload
  sudo systemctl enable --now mqttdashboard.service
  sudo systemctl status mqttdashboard.service --no-pager || true
fi

say "Done. Binary: $BIN"
cat <<EOF
Start in the foreground:
  cd "$SRC" && "$BIN" --config-file config/mqttclient.local.conf --settings config/dashboard.local.json
Check:
  curl --fail http://127.0.0.1:18080/api/status
EOF
