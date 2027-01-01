#!/usr/bin/env bash
# 3-online-create-psbt.sh
# Creates an unsigned PSBT that sends coins from your watch-only wallet.
# Usage: ./3-online-create-psbt.sh <destination_address> <amount_in_BTC>
# Example: ./3-online-create-psbt.sh bc1qexampleaddress 0.001
# Output: unsigned.psbt (copy this to the offline machine)

set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required. Install it first (e.g. sudo apt install jq)." >&2
    exit 1
fi

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <destination_address> <amount_in_BTC>" >&2
    exit 1
fi

WALLET="watch"
ADDRESS="$1"
AMOUNT="$2"

# Let the wallet pick the inputs and add a change output automatically.
bitcoin-cli -rpcwallet="$WALLET" walletcreatefundedpsbt \
    '[]' \
    "[{\"$ADDRESS\": $AMOUNT}]" \
    0 \
    '{"includeWatching": true}' \
    | jq -r '.psbt' > unsigned.psbt

echo "Saved unsigned.psbt. Copy it to the offline machine."
