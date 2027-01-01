# Bitcoin Core programs, in plain terms

**bitcoind** is the Bitcoin node itself. It runs in the background, downloads and verifies the whole blockchain, and talks to other nodes. Everything else either controls it or works alongside it.

```bash
bitcoind -daemon          # start the node in the background
bitcoin-cli stop          # shut it down cleanly
```

**bitcoin-cli** is the remote control for a running `bitcoind`. You type a command and it sends it to the node and prints the answer.

```bash
bitcoin-cli getblockchaininfo     # sync progress, current block height
bitcoin-cli getbalance            # your wallet balance (needs a wallet loaded)
```

**bitcoin-qt** is the same node as `bitcoind`, but with a graphical window for sending, receiving, and viewing transactions. It needs a desktop environment.

```bash
bitcoin-qt                # open the GUI
bitcoin-qt -testnet4      # open it on testnet4 (fake coins)
```

**bitcoin-tx** builds and inspects raw transactions offline. It never touches the network and is meant for advanced users (see [Offline signing with bitcoin-tx](../offline/bitcoin-tx-offline.md)).

```bash
bitcoin-tx -create outaddr=0.001:YOUR_ADDRESS     # build a raw transaction
bitcoin-tx -json RAW_TX_HEX                       # decode a raw transaction into readable form
```

**bitcoin-wallet** is an offline tool for creating and inspecting wallet files. Stop the node first, since the two shouldn't use the same wallet at once.

```bash
bitcoin-wallet -wallet=mywallet create     # create a new wallet file
bitcoin-wallet -wallet=mywallet info       # show wallet details
```

**bitcoin-util** is a small helper for niche tasks, such as `grind`, which is mostly used by developers and testers. Most people never need it.

```bash
bitcoin-util --help       # list what it can do
bitcoin-util --version    # show the version
```

**bitcoin** is a single wrapper that launches the other tools as subcommands, so you only have to remember one name.

```bash
bitcoin node              # same as running bitcoind
bitcoin rpc getblockcount # same as bitcoin-cli getblockcount
```
