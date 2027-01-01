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
  the wallet demo) needs Core 24+. The examples were written with recent
  Core releases (31.x); older versions may need adjusted RPC commands.
- **bash** 4+
- **jq** (`sudo apt install jq`)
- Optional: `bc` (for the `bitcoin-tx` example), `ufw`, `shellcheck`

## Repository map

Organized by topic rather than file type:

| Path | What it is |
| --- | --- |
| [`node/`](node/) | Bitcoin node setup: installer, datadir copy helper, permission hardening, `bitcoin.conf` templates, guides for [core tools](node/core-tools.md), [regtest](node/regtest.md), [signet](node/signet.md), and [testnet4](node/testnet4.md), and [Tor-only node setup](node/tor/README.md) (including the LAN firewall script) |
| [`wallet/`](wallet/README.md) | Wallet setup, exposure checks, regtest demos for "spend once, never reuse", plus [connecting wallets](wallet/connect.md) and [exporting wallets](wallet/exporting-wallets.md) |
| [`offline/`](offline/offline-psbt.md) | Air-gapped signing: the 5-script [PSBT workflow](offline/offline-psbt.md) and low-level [`bitcoin-tx` guide](offline/bitcoin-tx-offline.md) |
| [`electrs/`](electrs/readme.md) | Electrum server setup, configuration, lifecycle and diagnostic scripts |

## Quick start

### 1. Install Bitcoin Core

Download a release and its checksums/signatures from <https://bitcoincore.org/en/download/>
and verify them, then install:

```bash
sudo apt install jq
./node/install-bitcoin.sh bitcoin-<version>-x86_64-linux-gnu.tar.gz
```

The installer only unpacks and copies binaries; it does not verify checksums or
signatures for you.

### 2. Pick a configuration

Copy a template to your Bitcoin Core data directory and edit placeholders/LAN IPs:

```bash
cp node/bitcoin.conf.example ~/.bitcoin/bitcoin.conf
```

Templates use cookie authentication and bind RPC to localhost by default. If you need
LAN RPC, generate a hashed `rpcauth` line (see the template comments) and keep
`rpcbind`/`rpcallowip` restricted.

### 3. Choose a workflow

- **Learn on a fake chain:** [node/regtest.md](node/regtest.md), or run
  [`wallet/regtest_demo.sh`](wallet/regtest_demo.sh).
- **Keep keys offline:** [offline/offline-psbt.md](offline/offline-psbt.md).
- **Keep public keys hidden until spend:** [wallet/README.md](wallet/README.md).
- **Run an Electrum server:** [electrs/readme.md](electrs/readme.md), then see
  [wallet/connect.md](wallet/connect.md) to connect a wallet.

## Security notes

- Never commit `SECRET-backup.json`, descriptor exports with private keys (`listdescriptors true`),
  `descriptors.json`, `unsigned.psbt`, `signed-tx.hex`, or wallet files. `.gitignore`
  covers common names, but check `git status` before every commit.
- `node/tor/setup-ufw-lan.sh` intentionally resets UFW and must be reviewed/edited for
  your network before running; use `--dry-run` first and see `node/tor/README.md`.
- `node/secure-bitcoin.sh` tightens permissions under `~/.bitcoin` but does not touch
  the contents of symlinks.
- Keep real `electrs/electrs.toml` files private: they contain RPC credentials and are
  ignored by git.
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