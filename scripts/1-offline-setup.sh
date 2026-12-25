#!/usr/bin/env bash
# 1-offline-setup.sh
# Run ONCE on the offline machine. Creates the wallet that holds your private keys
# and exports the public descriptors for the online watch-only wallet.
# Output: descriptors.json (safe to copy to the online machine, contains no private keys)
#
# Note: the wallet is created WITHOUT a passphrase. This is intended for an
# air-gapped, physically secure machine. See docs/offline-psbt.md for the
# optional encryption steps.

set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required. Install it first (e.g. sudo apt install jq)." >&2
    exit 1
fi

WALLET="cold"

# Start the node with all networking disabled.
bitcoind -daemon -networkactive=0 -listen=0 -connect=0

# Create the wallet (descriptor wallet with private keys).
bitcoin-cli -rpcwait -named createwallet wallet_name="$WALLET"

# Export PUBLIC descriptors only, in the format importdescriptors expects.
bitcoin-cli -rpcwallet="$WALLET" listdescriptors \
    | jq '.descriptors | map({desc, timestamp, active, internal, range})' \
    > descriptors.json

echo "Created wallet '$WALLET' and saved descriptors.json"
echo "IMPORTANT: back up your keys with:"
echo "  bitcoin-cli -rpcwallet=$WALLET listdescriptors true > SECRET-backup.json"
echo "Store that file somewhere safe and never put it on an online machine."

bitcoin-cli stop
