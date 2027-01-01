#!/usr/bin/env bash
# 5-online-broadcast.sh
# Broadcasts the signed transaction to the Bitcoin network.
# Input: signed-tx.hex
# Output: the transaction ID (txid)

set -euo pipefail

if [[ ! -f signed-tx.hex ]]; then
    echo "Error: signed-tx.hex not found in $(pwd)" >&2
    exit 1
fi

TXID="$(bitcoin-cli sendrawtransaction "$(cat signed-tx.hex)")"
echo "Broadcast successful. Transaction ID: $TXID"
