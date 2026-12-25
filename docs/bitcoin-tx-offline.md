# Offline signing with bitcoin-tx (low-level)

`bitcoin-tx` works fully offline. It never connects to the network, so it can be used
without a running node.

It is a low-level tool and does much less for you than the [PSBT workflow](offline-psbt.md):

- **No wallet:** it can't look up your coins, so you must find the unspent output
  (txid, output number, amount, scriptPubKey) yourself on an online machine, using
  `bitcoin-cli listunspent` on a watch-only wallet.
- **Raw private keys:** signing needs a private key in WIF format. Modern descriptor
  wallets don't export WIF keys easily, so this suits keys you already hold in that
  format.
- **No safety net:** it doesn't calculate change or fees. Whatever you don't send to an
  output becomes the miner fee, so a math mistake can burn your coins.

For most people the [PSBT workflow](offline-psbt.md) is safer: it calculates change and
fees for you and shows you what you are signing. Use `bitcoin-tx` if you want to
understand how transactions work or need full manual control.

## Requirements

- Bitcoin Core (`bitcoin-tx`), `bash`, `bc` (`sudo apt install bc`)
- Run on an offline machine. Output: `signed-tx.hex`, which you broadcast from an
  online machine.
- Test on testnet4, signet, or regtest first by adding `-testnet4`, `-signet`, or
  `-regtest` to the `bitcoin-tx` command and using the corresponding addresses.
- Command syntax can vary between Bitcoin Core versions; check `bitcoin-tx --help`.

## Script

Before running, get these values on the **online** machine with:

```bash
bitcoin-cli -rpcwallet=watch listunspent
```

You need the txid, vout, scriptPubKey, and amount of the coin you are spending.

```bash
#!/usr/bin/env bash
# offline-bitcoin-tx.sh
# Builds and signs a transaction with bitcoin-tx. Needs NO network and NO running node.
# Run it on the offline machine. Output: signed-tx.hex (broadcast it from an online machine).
#
# Usage: ./offline-bitcoin-tx.sh

set -euo pipefail

# ---- Fill these in -------------------------------------------------------
TXID="PUT_TXID_HERE"                   # txid of the coin you are spending
VOUT=0                                 # output number of that coin
SCRIPT_PUBKEY="PUT_SCRIPTPUBKEY_HEX"   # scriptPubKey of that coin
INPUT_AMOUNT="0.00200000"              # amount of that coin in BTC

DEST_ADDRESS="PUT_DESTINATION_ADDRESS"
DEST_AMOUNT="0.00100000"               # amount to send in BTC

CHANGE_ADDRESS="PUT_YOUR_CHANGE_ADDRESS"
CHANGE_AMOUNT="0.00099000"             # INPUT - DEST - CHANGE = fee (here 0.00001000 BTC)
# --------------------------------------------------------------------------

# Show the fee so you can sanity-check it before signing.
FEE="$(echo "$INPUT_AMOUNT - $DEST_AMOUNT - $CHANGE_AMOUNT" | bc -l)"
echo "Fee will be: $FEE BTC"
read -r -p "Is this fee OK? (yes/no): " OK
[[ "$OK" == "yes" ]] || { echo "Cancelled."; exit 1; }

# Read the private key without showing it or saving it in shell history.
read -r -s -p "Private key (WIF): " WIF
echo

PREVTXS="[{\"txid\":\"$TXID\",\"vout\":$VOUT,\"scriptPubKey\":\"$SCRIPT_PUBKEY\",\"amount\":$INPUT_AMOUNT}]"
PRIVKEYS="[\"$WIF\"]"

# Build the transaction, then sign it.
bitcoin-tx -create \
    in="$TXID:$VOUT" \
    outaddr="$DEST_AMOUNT:$DEST_ADDRESS" \
    outaddr="$CHANGE_AMOUNT:$CHANGE_ADDRESS" \
    set=privatekeys:"$PRIVKEYS" \
    set=prevtxs:"$PREVTXS" \
    sign=ALL \
    > signed-tx.hex

echo "Saved signed-tx.hex"
echo "Check it with:  bitcoin-tx -json \$(cat signed-tx.hex)"
echo "Then copy it to the online machine and broadcast with:"
echo "  bitcoin-cli sendrawtransaction \$(cat signed-tx.hex)"
```

## Notes

- `read -s` keeps the WIF out of the terminal and shell history, but the signed
  transaction and shell process are still on the offline machine; treat that machine
  accordingly.
- Double-check the fee before confirming. If the fee is wrong, cancel and recompute.
- Keep your private key offline; never paste it into an online machine or commit
  `signed-tx.hex` to a repository.
