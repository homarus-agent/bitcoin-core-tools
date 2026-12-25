#!/usr/bin/env bash
# 4-offline-sign.sh
# Run on the OFFLINE machine. Signs unsigned.psbt with your private keys.
# Usage: ./4-offline-sign.sh
# Input:  unsigned.psbt
# Output: signed-tx.hex (copy this to the online machine)

set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required. Install it first (e.g. sudo apt install jq)." >&2
    exit 1
fi

WALLET="cold"

if [[ ! -f unsigned.psbt ]]; then
    echo "Error: unsigned.psbt not found in $(pwd)" >&2
    exit 1
fi

# Start the node with all networking disabled.
bitcoind -daemon -networkactive=0 -listen=0 -connect=0
bitcoin-cli -rpcwait getblockchaininfo > /dev/null
bitcoin-cli loadwallet "$WALLET" 2>/dev/null || true

PSBT="$(cat unsigned.psbt)"

# Show what you are about to sign. CHECK the address and amount!
echo "---- Transaction details ----"
bitcoin-cli decodepsbt "$PSBT" | jq '{outputs: [.tx.vout[] | {value, address: .scriptPubKey.address}], fee}'
echo "-----------------------------"
read -r -p "Sign this transaction? (yes/no): " ANSWER
if [[ "$ANSWER" != "yes" ]]; then
    echo "Cancelled."
    bitcoin-cli stop
    exit 1
fi

# Sign, then convert to a final raw transaction.
SIGNED="$(bitcoin-cli -rpcwallet="$WALLET" walletprocesspsbt "$PSBT" | jq -r '.psbt')"
RESULT="$(bitcoin-cli finalizepsbt "$SIGNED")"

if [[ "$(echo "$RESULT" | jq -r '.complete')" != "true" ]]; then
    echo "Error: transaction could not be fully signed." >&2
    bitcoin-cli stop
    exit 1
fi

echo "$RESULT" | jq -r '.hex' > signed-tx.hex
echo "Saved signed-tx.hex. Copy it to the online machine."

bitcoin-cli stop
