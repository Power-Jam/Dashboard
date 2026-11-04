#!/usr/bin/env bash
# Stops the live ("lora") and mock ("dash") tmux sessions and waits until their ports are free.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
stop_pipeline
