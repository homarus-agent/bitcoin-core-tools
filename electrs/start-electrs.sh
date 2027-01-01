#!/usr/bin/env bash
# Start electrs in the background with a higher open-file limit.
#
# ELECTRS_DIR defaults to ~/electrs.
# ./start-electrs.sh                     # start
# tail -f ~/electrs/electrs.log          # watch the log (Ctrl+C stops only tail)
# pgrep -ax electrs                      # check that it's running
# ./stop-electrs.sh                      # stop it
#
set -euo pipefail

ELECTRS_DIR="${ELECTRS_DIR:-$HOME/electrs}"
ELECTRS_BIN="${ELECTRS_BIN:-$ELECTRS_DIR/target/release/electrs}"
LOG_FILE="$ELECTRS_DIR/electrs.log"
NOFILE="${NOFILE:-65536}"

# Don't start a second copy.
if pgrep -x electrs >/dev/null; then
    echo "electrs is already running (PID $(pgrep -xo electrs))." >&2
    exit 1
fi

if ! ulimit -n "$NOFILE"; then
    echo "Cannot set the limit to $NOFILE (hard limit is $(ulimit -Hn))." >&2
    exit 1
fi

# Relative paths such as ./db resolve from here.
cd "$ELECTRS_DIR"

# nohup ignores the hangup signal sent when the terminal closes.
nohup "$ELECTRS_BIN" --jsonrpc-timeout-secs 120 "$@" >>"$LOG_FILE" 2>&1 </dev/null &
PID=$!

# Catch immediate failures such as a bad option or a port in use.
sleep 5
if ! kill -0 "$PID" 2>/dev/null; then
    echo "electrs exited at startup. Last log lines:" >&2
    tail -n 20 "$LOG_FILE" >&2
    exit 1
fi

echo "electrs is running in the background (PID $PID)."
echo "Log: $LOG_FILE"