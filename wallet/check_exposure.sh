#!/usr/bin/env bash
# check_exposure.sh
# Lists a wallet's unspent outputs and flags any on a reused address
# (meaning its public key may already be exposed on-chain).
#
# Usage:   ./check_exposure.sh <wallet_name>
# Network: defaults to Bitcoin Core's default (mainnet); override with BTC_CLI_ARGS (see setup_wallet.sh).
# Requires: bitcoin-cli and jq. The wallet must have avoid_reuse enabled for
# Bitcoin Core to report the "reused" field.

set -euo pipefail

WALLET_NAME="${1:?Usage: $0 <wallet_name>}"

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required. Install it first (e.g. sudo apt install jq)." >&2
  exit 1
fi

IFS=' ' read -r -a CLI_ARGS <<< "${BTC_CLI_ARGS-}"

cli() { bitcoin-cli "${CLI_ARGS[@]}" "-rpcwallet=${WALLET_NAME}" "$@"; }

AVOID_REUSE="$(cli getwalletinfo | jq -r '.avoid_reuse')"
if [[ "$AVOID_REUSE" != "true" ]]; then
  echo "WARNING: avoid_reuse is not enabled on this wallet, so reuse cannot be detected." >&2
  echo "Enable it with: bitcoin-cli -rpcwallet=${WALLET_NAME} setwalletflag avoid_reuse" >&2
  echo "Note: this may not catch reuse that happened before the flag was enabled." >&2
fi

echo "Unspent outputs (confirmations >= 0):"
printf '%-70s %-14s %-6s %s\n' "ADDRESS" "AMOUNT (BTC)" "TYPE" "REUSED"

cli listunspent 0 | jq -r '
  .[] |
  [
    .address,
    (.amount | tostring),
    ((.desc // "") | split("(")[0]),
    (if has("reused") then (.reused | tostring) else "unknown" end)
  ] | @tsv
' | while IFS=$'\t' read -r addr amount type reused; do
  printf '%-70s %-14s %-6s %s\n' "$addr" "$amount" "$type" "$reused"
done

echo
echo "Any row with REUSED=true should be moved to a brand-new address as soon as possible."
echo "Any TYPE other than 'wpkh' is not P2WPKH."
