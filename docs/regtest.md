# Bitcoin Regtest Development Guide

A simple Bitcoin development environment using Bitcoin Core, Bitcoin-Qt and bitcoin-cli.

## 1. What is Regtest?

Regtest (Regression Test Mode) is a private Bitcoin blockchain for development and testing.

- Mine blocks instantly.
- Create unlimited test BTC.
- Experiment with wallets and transactions.
- No real Bitcoin or mining hardware required.
- Completely isolated from Mainnet.

## 2. Start Bitcoin-Qt (GUI)

Start Regtest:

```
bitcoin-qt -regtest
```

Or use a dedicated data directory:

```
mkdir -p ~/bitcoin-regtest
bitcoin-qt -regtest -datadir=$HOME/bitcoin-regtest
```

**Important:** Use the same data directory for all subsequent commands.

## 3. Start Bitcoin Core (CLI)

Alternatively, run Bitcoin Core without the GUI:

```
bitcoind -regtest -daemon
```

Check blockchain information:

```
bitcoin-cli -regtest getblockchaininfo
```

Check network information:

```
bitcoin-cli -regtest getnetworkinfo
```

## 4. Create a Wallet

Create a wallet:

```
bitcoin-cli -regtest createwallet "testwallet"
```

Get a new receiving address:

```
bitcoin-cli -regtest getnewaddress
```

Check wallet information:

```
bitcoin-cli -regtest getwalletinfo
```

## 5. Mine Your First Blocks

Generate 101 blocks:

```
bitcoin-cli -regtest generatetoaddress 101 YOUR_ADDRESS
```

Why 101 blocks?

Coinbase rewards require 100 confirmations before they can be spent.

Check your balance:

```
bitcoin-cli -regtest getbalance
```

Expected balance: 50 BTC.

## 6. Send a Transaction

Generate another receiving address:

```
bitcoin-cli -regtest getnewaddress
```

Send 1 BTC:

```
bitcoin-cli -regtest sendtoaddress "RECIPIENT_ADDRESS" 1
```

Mine one block to confirm the transaction:

```
bitcoin-cli -regtest generatetoaddress 1 YOUR_ADDRESS
```

Inspect the transaction:

```
bitcoin-cli -regtest gettransaction YOUR_TXID
```

## 7. Useful Bitcoin CLI Commands

| Command             | Description                   |
| ------------------- | ----------------------------- |
| `getblockchaininfo` | Blockchain information        |
| `getnetworkinfo`    | Network information           |
| `getwalletinfo`     | Wallet information            |
| `getbalance`        | Wallet balance                |
| `getnewaddress`     | Generate address              |
| `getblockcount`     | Current block height          |
| `getblockhash 1`    | Get block hash                |
| `getblock HASH`     | Inspect a block               |
| `getmempoolinfo`    | Mempool information           |
| `getrawmempool`     | List unconfirmed transactions |
| `generatetoaddress` | Mine blocks instantly         |
| `getrawtransaction` | Inspect raw transaction       |
| `sendtoaddress`     | Send BTC                      |
| `stop`              | Stop Bitcoin Core             |

## 8. Bitcoin-Qt Built-in Console

In Bitcoin-Qt:

1. Open **Window → Console**.
2. Execute RPC commands directly, without the `bitcoin-cli -regtest` prefix.

Examples:

```
createwallet "testwallet"
getnewaddress
getbalance
getblockchaininfo
getblockcount
```

Mine blocks:

```
generatetoaddress 101 "YOUR_ADDRESS"
```

## 9. Optional bitcoin.conf

Default configuration location:

```
~/.bitcoin/bitcoin.conf
```

Example:

```
regtest=1
server=1
txindex=1
```

Start Bitcoin Core:

```
bitcoind -regtest -daemon
```

For a custom data directory, add `-datadir=$HOME/bitcoin-regtest` to both `bitcoind` and `bitcoin-cli` commands.

## 10. Stop Bitcoin Core

```
bitcoin-cli -regtest stop
```

For a custom data directory:

```
bitcoin-cli -regtest -datadir=$HOME/bitcoin-regtest stop
```

## 11. Reset Regtest

Stop Bitcoin Core first:

```
bitcoin-cli -regtest stop
```

Remove the Regtest blockchain:

```
rm -rf ~/.bitcoin/regtest
```

For a custom data directory:

```
rm -rf ~/bitcoin-regtest/regtest
```

Restart:

```
bitcoind -regtest -daemon
```

**Warning:** Resetting removes your Regtest blockchain and wallet data. Back up anything you want to keep.

## Recommended Development Setup

| Component      | Purpose                           |
| -------------- | --------------------------------- |
| Bitcoin Core   | Bitcoin node                      |
| Bitcoin-Qt     | Graphical interface               |
| bitcoin-cli    | Command-line control              |
| Python         | Automation and development        |
| JSON-RPC       | Application integration           |
| Sparrow Wallet | Wallet and transaction inspection |

## Learning Roadmap

1. Blockchain basics — blocks, mining and addresses.
2. Wallets — keys, addresses and UTXOs.
3. Transactions — signing, fees and broadcasting.
4. Bitcoin Script — P2PKH, SegWit and Taproot.
5. Python — Bitcoin JSON-RPC integration.
6. Advanced — multiple nodes, P2P networking and Lightning.

**Remember:** Regtest is completely isolated from Bitcoin Mainnet. All BTC generated here is for testing only.
