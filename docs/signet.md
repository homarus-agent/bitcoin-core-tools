# Signet guide

Signet is a public test network with free test coins. It is separate from testnet4 and mainnet; nothing here involves real bitcoin. Signet addresses generally start with `tb1`.

## 1. Start Bitcoin Core on signet

With the GUI:

```bash
bitcoin-qt -signet
```

Or as a daemon:

```bash
bitcoind -signet -daemon
```

## 2. Create a signet wallet

Open another terminal:

```bash
bitcoin-cli -signet createwallet "signetwallet"
```

Generate a receiving address:

```bash
bitcoin-cli -signet -rpcwallet=signetwallet getnewaddress
```

## 3. Get free signet BTC

You need test coins from a signet faucet, for example <https://bitcoinsignetfaucet.com/>. Faucets are third-party services and can change or go offline; use any reputable signet faucet if that one does not work.

## 4. Check your balance

```bash
bitcoin-cli -signet -rpcwallet=signetwallet getbalance
```

Check blockchain synchronization:

```bash
bitcoin-cli -signet getblockchaininfo
```

Check wallet transactions:

```bash
bitcoin-cli -signet -rpcwallet=signetwallet listtransactions
```

## 5. Send a test transaction

Once your wallet has received test BTC, generate a new receiving address:

```bash
bitcoin-cli -signet -rpcwallet=signetwallet getnewaddress
```

Send a small amount:

```bash
bitcoin-cli -signet -rpcwallet=signetwallet sendtoaddress "RECIPIENT_ADDRESS" 0.00001
```

Check the transaction status:

```bash
bitcoin-cli -signet -rpcwallet=signetwallet gettransaction YOUR_TXID
```
