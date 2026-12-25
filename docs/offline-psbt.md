# Offline Bitcoin signing with PSBTs

Private keys stay on an offline machine; only a signed transaction ever reaches the online one. Files move between the two machines on a USB stick.

Requirements: Bitcoin Core (`bitcoind`, `bitcoin-cli`), `jq` (`sudo apt install jq`), and `bash`.

> **Warning:** this workflow handles real funds. Test it on testnet4, signet, or regtest first by adding `-testnet4`, `-signet`, or `-regtest` to every `bitcoind`/`bitcoin-cli` call in the scripts and documentation. The scripts use Bitcoin Core's default datadir and network unless you edit them.

## Workflow

| # | Machine | Script | Input → Output |
| --- | --- | --- | --- |
| 1 | Offline (once) | [`1-offline-setup.sh`](../scripts/1-offline-setup.sh) | → `descriptors.json` (public only) |
| 2 | Online (once) | [`2-online-setup.sh`](../scripts/2-online-setup.sh) | `descriptors.json` → watch-only wallet `watch` |
| 3 | Online | [`3-online-create-psbt.sh`](../scripts/3-online-create-psbt.sh) | `<address> <amount_BTC>` → `unsigned.psbt` |
| 4 | Offline | [`4-offline-sign.sh`](../scripts/4-offline-sign.sh) | `unsigned.psbt` → `signed-tx.hex` |
| 5 | Online | [`5-online-broadcast.sh`](../scripts/5-online-broadcast.sh) | `signed-tx.hex` → txid |

Run each script from the directory that holds the transfer files, for example:

```bash
./3-online-create-psbt.sh bc1qexampleaddress 0.001
```

### Step 1: offline machine

`1-offline-setup.sh` starts `bitcoind` with networking disabled, creates the `cold`
wallet, exports only the public descriptors to `descriptors.json`, and stops the node.
It creates the wallet **without a passphrase** and assumes the offline machine is
physically secure. If you want an encrypted wallet, create it with a passphrase (or
encrypt it afterwards with `bitcoin-cli -rpcwallet=cold encryptwallet`) and unlock it
on the offline machine before step 4:

```bash
bitcoin-cli -rpcwallet=cold walletpassphrase "YOUR_PASSPHRASE" 60
```

### Step 2: online machine

`2-online-setup.sh` creates the watch-only wallet `watch` and imports `descriptors.json`.
The node must be synced to see your balance.

### Step 3: online machine

```bash
./3-online-create-psbt.sh <destination_address> <amount_in_BTC>
```

The watch-only wallet selects inputs, adds a change output, and saves `unsigned.psbt`.
Copy that file to the offline machine.

### Step 4: offline machine

`4-offline-sign.sh` displays the outputs and fee, asks for confirmation, signs the PSBT,
and writes `signed-tx.hex`. **Check the addresses, amounts, and fee before confirming** —
that verification is the whole point of this setup.

### Step 5: online machine

`5-online-broadcast.sh` sends the raw transaction and prints its txid.

## Notes

- **Back up keys:** step 1 prints the command to save `SECRET-backup.json`; without it, a
  dead offline machine means lost funds. Store the backup offline only — never put it on
  an online machine or commit it to git.
- **Never commit transfer files** (`descriptors.json`, `SECRET-backup.json`,
  `unsigned.psbt`, `signed-tx.hex`); they are listed in `.gitignore`.
- **No sync needed offline:** the PSBT already carries all data required to sign.
