#!/usr/bin/env bash
# Show whether electrs is busy and how far the node has got.
set -euo pipefail

PID="$(pgrep -xo electrs)" || { echo "electrs is not running." >&2; exit 1; }

echo "--- CPU and memory ---"
ps -o pid,etime,%cpu,%mem,stat -p "$PID"

echo "--- Disk bytes read/written over 10 seconds ---"
read_bytes()  { awk '/^read_bytes/  {print $2}' "/proc/$PID/io"; }
write_bytes() { awk '/^write_bytes/ {print $2}' "/proc/$PID/io"; }
r1=$(read_bytes); w1=$(write_bytes)
sleep 10
r2=$(read_bytes); w2=$(write_bytes)
echo "read:  $(( (r2 - r1) / 10485760 )) MB/s"
echo "write: $(( (w2 - w1) / 10485760 )) MB/s"

echo "--- Open files ---"
find "/proc/$PID/fd" -mindepth 1 -maxdepth 1 | wc -l

echo "--- Node height (compare with the electrs log) ---"
bitcoin-cli getblockcount || echo "bitcoin-cli failed; check its RPC settings."
