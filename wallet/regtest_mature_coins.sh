#!/usr/bin/env bash
# regtest_mature_coins.sh
# Mines blocks into a separate "sink" wallet so another wallet's immature
# mining rewards (which need 100 confirmations) become spendable.
#
# Usage:   ./regtest_mature_coins.sh <wallet_to_check> [blocks]
#          blocks defaults to 100.
# Network: defaults to regtest; override with BTC_CLI_ARGS (see setup_wallet.sh).
# Requires: bitcoin-cli and jq, and a running regtest node.

set -euo pipefail

WALLET_NAME="${1:?Usage: $0 <wallet_to_check> [blocks]}"
TOTAL="${2:-100}"
SINK="demo_sink"

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required. Install it first (e.g. sudo apt install jq)." >&2
  exit 1
fi

IFS=' ' read -r -a CLI_ARGS <<< "${BTC_CLI_ARGS--regtest}"

# 120-second RPC timeout: a stuck call fails with an error instead of hanging.
cli() { bitcoin-cli "${CLI_ARGS[@]}" -rpcclienttimeout=120 "$@"; }

# Create the sink wallet if needed; load it if it exists but isn't loaded.
if ! cli -named createwallet wallet_name="$SINK" >/dev/null 2>&1; then
  cli loadwallet "$SINK" >/dev/null 2>&1 || true
fi

SINK_ADDR="$(cli "-rpcwallet=$SINK" getnewaddress "" bech32)"

echo "Before: $(cli "-rpcwallet=$WALLET_NAME" getbalances | jq -c '.mine')"
echo "Mining $TOTAL blocks into wallet '$SINK'..."

DONE=0
while (( DONE < TOTAL )); do
  N=$(( TOTAL - DONE < 10 ? TOTAL - DONE : 10 ))
  cli generatetoaddress "$N" "$SINK_ADDR" >/dev/null
  DONE=$(( DONE + N ))
  echo "  mined ${DONE}/${TOTAL} (chain height: $(cli getblockcount))"
done

echo "After:  $(cli "-rpcwallet=$WALLET_NAME" getbalances | jq -c '.mine')"
echo
echo "'trusted' is your spendable balance; 'immature' should now be near 0."
