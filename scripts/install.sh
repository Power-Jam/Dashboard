#!/usr/bin/env bash
# One-time install on the Pi:
#   1. system packages (build tools, MariaDB, tmux, mosquitto test clients)
#   2. SNode.C + MQTTSuite (mqttbroker, mqttbridge, mqttcli, mqttstore), built from
#      external/ into /usr/local, but only if they are not installed yet
#   3. the dashboard (scripts/install-dashboard.sh); extra options are passed on, e.g. --schema
# Usage: bash scripts/install.sh [--schema] [--systemd]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

say() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

say "Checking this Pi"
arch=$(dpkg --print-architecture)
. /etc/os-release
echo "Architecture: $arch, release: ${VERSION_CODENAME:-unknown}"

say "Installing system packages"
# 'apt-get update' fails while any apt source is broken (e.g. the SNodeC feed); carry on anyway.
sudo apt-get update || echo "  warning: apt-get update reported errors, continuing"
sudo apt-get install -y build-essential cmake ninja-build pkg-config g++ git python3 \
    ca-certificates curl libssl-dev nlohmann-json3-dev libbluetooth-dev libmagic-dev \
    libmariadb-dev libncurses-dev mariadb-server tmux mosquitto-clients

missing=()
for t in mqttbroker mqttbridge mqttcli mqttstore; do
    command -v "$t" >/dev/null || missing+=("$t")
done

if (( ${#missing[@]} )); then
    say "Missing: ${missing[*]} -> building SNode.C and MQTTSuite from source (slow on a Pi)"
    git -C "$ROOT" submodule update --init external/snode.c external/mqttsuite
    jobs=$(nproc 2>/dev/null || echo 2)
    for p in snode.c mqttsuite; do
        cmake -S "$ROOT/external/$p" -B "$ROOT/build/$p" -G Ninja -DCMAKE_BUILD_TYPE=Release
        cmake --build "$ROOT/build/$p" --parallel "$jobs"
        sudo cmake --install "$ROOT/build/$p"
        sudo ldconfig
    done
else
    say "SNode.C / MQTTSuite already installed: $(command -v mqttbroker)"
fi

say "Building the dashboard"
bash "$ROOT/scripts/install-dashboard.sh" "$@"

echo
echo "Next:"
echo "  bash scripts/setup-bridge.sh     # only if config/bridge.json does not exist yet"
echo "  bash scripts/configure-live.sh   # writes config/live/* for your TTN application"
echo "  bash scripts/start-all.sh"
