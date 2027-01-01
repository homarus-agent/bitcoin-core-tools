#!/usr/bin/env bash
# Collect information about an unresponsive electrs. Read-only.
set -uo pipefail

PID="$(pgrep -xo electrs)" || { echo "electrs is not running." >&2; exit 1; }

echo "--- Threads (state and what they wait on) ---"
ps -L -o tid,stat,%cpu,time,wchan:30,comm -p "$PID"

echo "--- Sockets on ports 50001 and 8332 ---"
ss -tan | grep -E 'State|:50001|:8332'

echo "--- Node RPC response time ---"
time bitcoin-cli getmempoolinfo

echo "--- electrs metrics ---"
curl -s --max-time 10 http://127.0.0.1:4224/ | grep -v '^#' | head -n 60
