# bitcoin-core quantum-hidden

Tools for keeping Bitcoin public keys hidden from quantum attackers. Hash-based
addresses (P2PKH, P2SH, P2WPKH/P2WSH) hide the public key until you spend, so an
attacker has nothing to attack until you broadcast. The only remaining risk is
the short window between broadcast and confirmation. Old pay-to-public-key
outputs, reused addresses, and Taproot key-path spends are the most exposed.

> **Warning:** these scripts create wallets and can spend real bitcoin on mainnet.
> Rehearse on regtest first. Never share descriptors or an xpub — they let anyone
> derive every public key — and never share a seed or xprv with anyone.

**Recommendation: P2WPKH** (native SegWit, `bc1q...`) — one key, no script or
multisig complexity, lowest fees, and supported everywhere. The key stays hidden
until you spend; a fast, cheap spend also shortens the broadcast-to-confirmation
window. (Q-Proof supports `1`, `3`, and `bc1q` if you want an ownership record
later.)

Why not the others: P2PKH (`1...`) has the same protection but larger, costlier
transactions; P2SH (`3...`) is for multisig/legacy and only a 160-bit hash;
P2WSH's 256-bit hash is worth it only if you later want multisig.

## Setup

Add to `bitcoin.conf` (Linux `~/.bitcoin/`, macOS `~/Library/Application Support/Bitcoin/`,
Windows `%APPDATA%\Bitcoin\`) and restart `bitcoind`:

```ini
addresstype=bech32   # bc1q / P2WPKH receive addresses
changetype=bech32    # same format for change
server=1             # enable bitcoin-cli RPC
# testnet4=1         # uncomment to test on testnet4 first
```

Requires `bitcoin-cli` and `jq`, plus a running `bitcoind` with `server=1`. `sendall`
(used by `regtest_demo.sh`) needs Bitcoin Core 24 or newer.

Networks: `setup_wallet.sh` and `check_exposure.sh` use Bitcoin Core's default
(mainnet), while `regtest_demo.sh` and `regtest_mature_coins.sh` default to
regtest. Override any script with `BTC_CLI_ARGS`, e.g. `BTC_CLI_ARGS="-testnet4"`
or `BTC_CLI_ARGS="-regtest"`; leave it unset (or empty) for mainnet.

## Scripts

| Script | Purpose | Default network |
| --- | --- | --- |
| `setup_wallet.sh <name>` | Create an encrypted wallet with `avoid_reuse` enabled and print one fresh P2WPKH address. Prompts twice for a passphrase (read from stdin, never the process list). | mainnet |
| `check_exposure.sh <name>` | List UTXOs and flag reused addresses (`REUSED=true`) and non-`wpkh` outputs. Warns if `avoid_reuse` is not enabled. | mainnet |
| `regtest_mature_coins.sh <name> [blocks]` | Mine `blocks` (default 100) into a separate sink wallet so `<name>`'s coinbase rewards gain 100 confirmations and become spendable. | regtest |
| `regtest_demo.sh` | Rehearse "spend once, never reuse" with fake coins, running the exposure check at each step. Mines 101 blocks so the first coinbase reward matures. | regtest |

## Quick start

```bash
./regtest_demo.sh                      # safe rehearsal on regtest (needs a running regtest node)
./setup_wallet.sh quantum_cautious     # real wallet (prompts for a passphrase)
./check_exposure.sh quantum_cautious
```

`regtest_demo.sh` creates a miner and a cautious wallet, then shows the exposure
check at three steps: a fresh address A (`REUSED=false`), after spending A to a
new address B (`REUSED=false` for B — A's key is now exposed), and after someone
pays A again (`REUSED=true` for A, the mistake to avoid). On regtest, coinbase
rewards need 100 confirmations before they are spendable; `regtest_demo.sh`
mines 101 blocks to mature the first reward, and `regtest_mature_coins.sh` can
mature additional wallets.

Move any output showing `REUSED=true` to a brand-new address immediately. Never
share descriptors or an xpub — they let anyone derive every public key.

## More

- [Exporting wallets to Sparrow, Electrum, or BTCPay](exporting-wallets.md)
- [Offline PSBT signing workflow](../docs/offline-psbt.md)

## Donations

If you find this project useful, you can support its development with Bitcoin.

```
bc1q6jskxdgjevhs407gw0th2k3tkzg092hsymu72d
```

Scan or tap:

![Bitcoin donation QR code](bc1q6jskxdgjevhs407gw0th2k3tkzg092hsymu72d.png)

## Disclaimer

Educational software, provided as-is with no warranties. Use at your own risk.