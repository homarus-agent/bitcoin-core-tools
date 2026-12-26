#!/usr/bin/env bash
# Start electrs once in the background, logging to electrs.log.
set -euo pipefail

# electrs reads ./electrs.toml from this folder
cd "$HOME/electrs"

# Don't start a second copy
if pgrep -x electrs >/dev/null; then
    echo "electrs is already running"
    exit 0
fi

nohup ./target/release/electrs >> electrs.log 2>&1 &
echo "electrs started with PID $!"
