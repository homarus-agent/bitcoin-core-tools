#!/usr/bin/env bash
# Copy a Bitcoin Core data directory to another disk.
#
# Usage: ./copy-bitcoin.sh SOURCE_DATADIR DEST_DATADIR
# Example: ./copy-bitcoin.sh /home/bitcoin/.bitcoin /mnt/newdisk/bitcoin
#
# Stop bitcoind first. The destination must be dedicated to this copy, because
# files in blocks/, chainstate/ and indexes/ that are not in the source are deleted.

set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 SOURCE_DATADIR DEST_DATADIR" >&2
    exit 1
fi

SRC="$(realpath "$1")"
DST="$(realpath -m "$2")"

# Basic safety checks
command -v rsync >/dev/null || { echo "rsync is not installed" >&2; exit 1; }
[[ -d "$SRC/blocks" && -d "$SRC/chainstate" ]] || {
    echo "$SRC does not look like a mainnet Bitcoin datadir" >&2; exit 1; }
[[ "$DST/" != "$SRC/"* && "$SRC/" != "$DST/"* ]] || {
    echo "Source and destination must not contain each other" >&2; exit 1; }
if pgrep -x 'bitcoind|bitcoin-qt|bitcoin-node' >/dev/null; then
    echo "Bitcoin Core is still running. Stop it first." >&2
    exit 1
fi

mkdir -p "$DST"

# Databases and block files: make the destination an exact mirror
for dir in blocks chainstate chainstate_snapshot indexes; do
    if [[ -d "$SRC/$dir" ]]; then
        rsync -aH --delete --info=progress2 "$SRC/$dir/" "$DST/$dir/"
    fi
done

# Wallets, config and optional state: copy without deleting anything
for item in wallets wallet.dat bitcoin.conf settings.json peers.dat \
            anchors.dat mempool.dat fee_estimates.dat banlist.json; do
    if [[ -e "$SRC/$item" ]]; then
        rsync -aH --info=progress2 "$SRC/$item" "$DST/"
    fi
done

sync
echo "Done. Now point bitcoind at: $DST"
