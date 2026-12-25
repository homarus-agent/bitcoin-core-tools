#!/usr/bin/env bash
# regtest_demo.sh
# Rehearses the "spend once, never reuse" cycle on regtest with fake coins.
#
# 1. A miner wallet gets mature coins and sends 1 BTC to a fresh address (A)
#    of a cautious wallet.
# 2. The cautious wallet spends everything from A to a brand-new address (B).
#    A's public key is now exposed on-chain.
# 3. The miner pays A again (the mistake we want to avoid). The check should
#    then flag that output as reused.
#
# Usage:   ./regtest_demo.sh
# Network: defaults to regtest; override with BTC_CLI_ARGS (see setup_wallet.sh).
# Requires: bitcoin-cli, jq, a running regtest node, and check_exposure.sh
#           in the same directory.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IFS=' ' read -r -a CLI_ARGS <<< "${BTC_CLI_ARGS--regtest}"

MINER="demo_miner"
SAVER="demo_cautious"

# 120-second RPC timeout: a stuck call fails with an error instead of hanging.
cli() { bitcoin-cli "${CLI_ARGS[@]}" -rpcclienttimeout=120 "$@"; }
miner() { cli "-rpcwallet=${MINER}" "$@"; }
saver() { cli "-rpcwallet=${SAVER}" "$@"; }

# Create the wallet if it doesn't exist; load it if it exists but isn't loaded.
ensure_wallet() {
  local name="$1"; shift
  if cli -named createwallet wallet_name="$name" "$@" >/dev/null 2>&1; then
    return 0
  fi
  cli loadwallet "$name" >/dev/null 2>&1 || true
}

# Mine blocks in small batches and print progress.
mine_blocks() {
  local total="$1" addr="$2" batch=10 done_count=0 n
  while (( done_count < total )); do
    n=$(( total - done_count < batch ? total - done_count : batch ))
    cli generatetoaddress "$n" "$addr" >/dev/null
    done_count=$(( done_count + n ))
    echo "  mined ${done_count}/${total} (chain height: $(cli getblockcount))"
  done
}

echo "Setting up wallets..."
ensure_wallet "$MINER"
ensure_wallet "$SAVER" avoid_reuse=true

MINER_ADDR="$(miner getnewaddress "" bech32)"

# Only mine if the miner wallet doesn't already have spendable (mature) coins.
# Coinbase rewards need 100 confirmations, so 101 blocks are needed on a fresh wallet.
MINER_BAL="$(miner getbalance)"
if jq -e -n --argjson b "$MINER_BAL" '$b >= 2' >/dev/null; then
  echo "Miner wallet already has $MINER_BAL BTC spendable; skipping mining."
else
  echo "Mining 101 blocks so the first reward matures..."
  mine_blocks 101 "$MINER_ADDR"
fi

ADDR_A="$(saver getnewaddress "" bech32)"
echo
echo "Step 1: miner sends 1 BTC to the cautious wallet's fresh address A:"
echo "  A = $ADDR_A"
miner sendtoaddress "$ADDR_A" 1.0 >/dev/null
cli generatetoaddress 1 "$MINER_ADDR" >/dev/null
"$HERE/check_exposure.sh" "$SAVER"

ADDR_B="$(saver getnewaddress "" bech32)"
echo
echo "Step 2: cautious wallet spends ALL of A to a new address B (A's public key is now exposed):"
echo "  B = $ADDR_B"
saver sendall "[\"$ADDR_B\"]" >/dev/null
cli generatetoaddress 1 "$MINER_ADDR" >/dev/null
"$HERE/check_exposure.sh" "$SAVER"

echo
echo "Step 3: someone pays A again (address reuse). A's key is already public, so this output is exposed:"
miner sendtoaddress "$ADDR_A" 0.5 >/dev/null
cli generatetoaddress 1 "$MINER_ADDR" >/dev/null
"$HERE/check_exposure.sh" "$SAVER"

echo
echo "Expected: step 1 REUSED=false, step 2 REUSED=false for B, step 3 REUSED=true for A."
