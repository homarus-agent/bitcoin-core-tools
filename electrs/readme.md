# Electrum Server in Rust  

https://github.com/romanz/electrs

## Scripts

| File | Purpose |
| --- | --- |
| `build-electrs.sh` | Clone and build electrs |
| `start-electrs.sh` | Start electrs in the background (with a higher open-file limit) |
| `stop-electrs.sh` | Ask electrs to stop |
| `collect-information.sh` | Read-only diagnostics for an unresponsive electrs |
| `compare-block-height.sh` | Compare electrs and bitcoind block heights |
| `disk-working.sh` | Sample database disk throughput and I/O pressure |
| `electrs-is-busy.sh` | Show whether electrs is busy and how far the node has got |

Configuration: copy one of the `electrs.toml.example*` files to `electrs.toml` and edit it. Keep your real `electrs.toml` private (it contains RPC credentials); it is ignored by git.

Wait until electrs has finished indexing before expecting a wallet to connect. See [Connecting wallets](../wallet/connect.md) for Electrum, Sparrow, and BlueWallet setup.

## Disclaimer

Educational software, provided as-is with no warranties. Use at your own risk.