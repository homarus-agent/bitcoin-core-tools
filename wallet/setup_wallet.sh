#!/usr/bin/env bash
# setup_wallet.sh
# Creates an encrypted Bitcoin Core wallet with avoid_reuse enabled,
# then prints one fresh P2WPKH receive address.
#
# Usage:   ./setup_wallet.sh <wallet_name>
# Network: defaults to Bitcoin Core's default (mainnet). For another network,
#          set BTC_CLI_ARGS, e.g.
#          BTC_CLI_ARGS="-testnet4" ./setup_wallet.sh mywallet
#          BTC_CLI_ARGS="-regtest" ./setup_wallet.sh mywallet
# Requires: bitcoin-cli in PATH and a running bitcoind with server=1.

set -euo pipefail

WALLET_NAME="${1:?Usage: $0 <wallet_name>}"

# Split BTC_CLI_ARGS into an array; default is Bitcoin Core's default (mainnet).
IFS=' ' read -r -a CLI_ARGS <<< "${BTC_CLI_ARGS-}"

cli() { bitcoin-cli "${CLI_ARGS[@]}" "$@"; }

# Read the passphrase without echoing it to the terminal.
read -r -s -p "Choose a wallet passphrase: " PASS
echo
read -r -s -p "Repeat passphrase: " PASS2
echo

if [[ "$PASS" != "$PASS2" ]]; then
  echo "Passphrase entries do not match." >&2
  exit 1
fi

# Pass the passphrase via stdin (-stdin) so it does not appear in the process list.
printf 'passphrase=%s\n' "$PASS" | cli -named -stdin createwallet \
  wallet_name="$WALLET_NAME" \
  avoid_reuse=true

unset PASS PASS2

echo
echo "Wallet '$WALLET_NAME' created. Fresh receive address (P2WPKH):"
cli -rpcwallet="$WALLET_NAME" getnewaddress "" bech32

echo
echo "Back up the wallet (bitcoin-cli backupwallet) and keep the backup safe."
echo "Never share descriptors or an xpub: they let anyone derive every public key."
