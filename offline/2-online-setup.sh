#!/usr/bin/env bash
# 2-online-setup.sh
# Run ONCE on the online machine, in the folder containing descriptors.json.
# Creates a watch-only wallet that can see your funds but cannot spend them.

set -euo pipefail

WALLET="watch"

# Make sure the node is running (it must be synced to see your balance).
bitcoind -daemon 2>/dev/null || true

# Create an empty watch-only wallet (no private keys).
bitcoin-cli -rpcwait -named createwallet \
    wallet_name="$WALLET" \
    disable_private_keys=true \
    blank=true

# Import the public descriptors exported by the offline machine.
bitcoin-cli -rpcwallet="$WALLET" importdescriptors "$(cat descriptors.json)"

echo "Watch-only wallet '$WALLET' is ready."
echo "Get a receiving address with: bitcoin-cli -rpcwallet=$WALLET getnewaddress"
