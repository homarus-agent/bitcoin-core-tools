# Testnet4 guide

Testnet4 is Bitcoin's current public test network. Its coins have no value. `-testnet4` requires Bitcoin Core 28 or newer.

## Start Bitcoin Core

With the GUI:

```bash
bitcoin-qt -testnet4
```

Or start the daemon:

```bash
bitcoind -testnet4 -daemon
```

## Useful commands

| Action | Command |
| --- | --- |
| Blockchain info | `bitcoin-cli -testnet4 getblockchaininfo` |
| Network info | `bitcoin-cli -testnet4 getnetworkinfo` |
| Create wallet | `bitcoin-cli -testnet4 createwallet "testwallet"` |
| Get address | `bitcoin-cli -testnet4 -rpcwallet=testwallet getnewaddress` |
| Check balance | `bitcoin-cli -testnet4 -rpcwallet=testwallet getbalance` |
| Block height | `bitcoin-cli -testnet4 getblockcount` |
| Mempool | `bitcoin-cli -testnet4 getmempoolinfo` |
| Stop node | `bitcoin-cli -testnet4 stop` |

## Getting test coins

Use a testnet4 faucet to send free test coins to your address. Testnet4 coins cannot be used on mainnet.

## Ports

- P2P: `48333`
- RPC: `48332` (localhost only by default; see [configs/bitcoin.conf.testnet4](../configs/bitcoin.conf.testnet4))
