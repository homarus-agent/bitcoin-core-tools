# bitcoin-core-tools

A collection of practical guides, config templates, and bash scripts for running and
using Bitcoin Core: test networks, an air-gapped PSBT signing workflow, node hardening,
and wallet practices that keep public keys hidden until you spend.

> **Warning:** this is educational software, provided as-is with no warranties. It
> handles real keys and real bitcoin in some scripts. Use at your own risk, test on
> testnet4/signet/regtest first, and never commit wallets, seeds, descriptors with
> private keys, or signed/unsigned transactions to this repository.

## Requirements

- **Bitcoin Core** — `-testnet4` and descriptor wallets need Core 28+; `sendall` (used by
  the quantum-hidden-wallet demo) needs Core 24+. The examples were written with recent
  Core releases (31.x); older versions may need adjusted RPC commands.
- **bash** 4+
- **jq** (`sudo apt install jq`)
- Optional: `bc` (for the `bitcoin-tx` example), `ufw`, `shellcheck`

## Repository map

| Path | What it is |
| --- | --- |
| [`docs/core-tools.md`](docs/core-tools.md) | Plain-language tour of `bitcoind`, `bitcoin-cli`, `bitcoin-qt`, `bitcoin-tx`, and friends |
| [`docs/regtest.md`](docs/regtest.md) | Regtest development guide: wallets, mining, transactions, reset |
| [`docs/signet.md`](docs/signet.md) | Signet setup and faucet workflow |
| [`docs/testnet4.md`](docs/testnet4.md) | Testnet4 setup and useful commands |
| [`docs/offline-psbt.md`](docs/offline-psbt.md) | Air-gapped PSBT signing workflow (5 scripts) |
| [`docs/bitcoin-tx-offline.md`](docs/bitcoin-tx-offline.md) | Low-level offline signing with `bitcoin-tx` |
| [`configs/`](configs/) | Example `bitcoin.conf` templates for mainnet, regtest, signet, testnet4 |
| [`scripts/`](scripts/) | Offline/online PSBT scripts, Bitcoin Core installer, permission hardening, firewall helper |
| [`quantum-hidden-wallet/`](quantum-hidden-wallet/README.md) | Wallet setup, exposure checks, and regtest demos for "spend once, never reuse" |

## Quick start

### 1. Install Bitcoin Core

Download a release and its checksums/signatures from <https://bitcoincore.org/en/download/>
and verify them, then install:

```bash
sudo apt install jq
./scripts/install-bitcoin.sh bitcoin-<version>-x86_64-linux-gnu.tar.gz
```

The installer only unpacks and copies binaries; it does not verify checksums or
signatures for you.

### 2. Pick a configuration

Copy a template to your Bitcoin Core data directory and edit placeholders/LAN IPs:

```bash
cp configs/bitcoin.conf.example ~/.bitcoin/bitcoin.conf
```

Templates use cookie authentication and bind RPC to localhost by default. If you need
LAN RPC, generate a hashed `rpcauth` line (see the template comments) and keep
`rpcbind`/`rpcallowip` restricted.

### 3. Choose a workflow

- **Learn on a fake chain:** [docs/regtest.md](docs/regtest.md), or run
  [`quantum-hidden-wallet/regtest_demo.sh`](quantum-hidden-wallet/regtest_demo.sh).
- **Keep keys offline:** [docs/offline-psbt.md](docs/offline-psbt.md).
- **Keep public keys hidden until spend:** [quantum-hidden-wallet/README.md](quantum-hidden-wallet/README.md).

## Security notes

- Never commit `SECRET-backup.json`, descriptor exports with private keys (`listdescriptors true`),
  `descriptors.json`, `unsigned.psbt`, `signed-tx.hex`, or wallet files. `.gitignore`
  covers common names, but check `git status` before every commit.
- `scripts/setup-firewall.sh` intentionally resets UFW and must be reviewed/edited for
  your network before running; see the notes at the top of the script.
- `scripts/secure-bitcoin.sh` tightens permissions under `~/.bitcoin` but does not touch
  the contents of symlinks.
- Report security issues privately as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)

## Donations

If you find this project useful, you can support its development with Bitcoin.

```
bc1q6jskxdgjevhs407gw0th2k3tkzg092hsymu72d
```

Scan or tap:

![Bitcoin donation QR code](bc1q6jskxdgjevhs407gw0th2k3tkzg092hsymu72d.png)

## Disclaimer

Educational software, provided as-is with no warranties. Use at your own risk.