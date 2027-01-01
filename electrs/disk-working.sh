#!/usr/bin/env bash
# Show the database disk type, throughput, busy time and memory pressure. Read-only.
set -uo pipefail

DB_DIR="${DB_DIR:-${ELECTRS_DIR:-$HOME/electrs}/db}"
SECONDS_TO_SAMPLE=60

PID="$(pgrep -xo electrs)" || { echo "electrs is not running." >&2; exit 1; }
SOURCE="$(findmnt -no SOURCE --target "$DB_DIR")"
SOURCE="${SOURCE%%[*}"   # drop a btrfs subvolume suffix
DEVNO="$(lsblk -dno MAJ:MIN "$SOURCE" | tr -d ' ')"
STAT="/sys/dev/block/$DEVNO/stat"

echo "--- Disk holding the database (ROTA 1 usually means spinning disk) ---"
lsblk -s -o NAME,TYPE,ROTA,TRAN,SIZE,MODEL "$SOURCE"
df -h "$DB_DIR"

proc_bytes() { awk -v key="$1:" '$1 == key {print $2}' "/proc/$PID/io"; }
# Fields: sectors read, sectors written, milliseconds spent busy.
disk_stats() { awk '{print $3, $7, $10}' "$STAT"; }

echo "--- Sampling for $SECONDS_TO_SAMPLE seconds ---"
pr1=$(proc_bytes read_bytes); pw1=$(proc_bytes write_bytes)
read -r dr1 dw1 busy1 < <(disk_stats)
sleep "$SECONDS_TO_SAMPLE"
pr2=$(proc_bytes read_bytes); pw2=$(proc_bytes write_bytes)
read -r dr2 dw2 busy2 < <(disk_stats)

# Disk sectors in this file are always 512 bytes.
echo "electrs read:  $(( (pr2 - pr1) / 1024 / SECONDS_TO_SAMPLE )) KB/s"
echo "electrs write: $(( (pw2 - pw1) / 1024 / SECONDS_TO_SAMPLE )) KB/s"
echo "disk read:     $(( (dr2 - dr1) / 2 / SECONDS_TO_SAMPLE )) KB/s"
echo "disk write:    $(( (dw2 - dw1) / 2 / SECONDS_TO_SAMPLE )) KB/s"
echo "disk busy:     $(( (busy2 - busy1) / (SECONDS_TO_SAMPLE * 10) ))%"

echo "--- Memory and I/O pressure ---"
free -h
cat /proc/pressure/io
