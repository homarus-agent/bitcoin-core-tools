# Connecting wallets

## Sparrow

Sparrow can talk to Bitcoin Core directly, so **you don't need Fulcrum or any Electrum server** for this.

![Sparrow](./Sparrow.png)

## Electrum

Electrum connects to [electrs](../electrs/readme.md). Start Electrum with these options after closing any copy that's already open:

```bash
# --oneserver stops Electrum from also connecting to public servers
# If you use an AppImage, replace "electrum" with its full path
electrum --oneserver --server 127.0.0.1:50001:t
```

In the app, check the network settings (click the status dot in the bottom-right corner): the server should be `127.0.0.1:50001:t`, with automatic server selection turned off. Selecting the server there alone isn't enough, because Electrum still contacts other servers for block headers unless `oneserver` is on.

Wait until electrs has finished indexing before expecting it to connect. If Electrum runs on a different computer, `127.0.0.1` won't reach it. Run this on that computer first and leave it open (replace `SERVER_IP` with your server's address):

```bash
# Forward local port 50001 to electrs on the server over SSH.
ssh -N -L 50001:127.0.0.1:50001 user@SERVER_IP
```

Alternatively, open electrs to your LAN (adjust the subnet to match):

```bash
sudo ufw allow from 192.0.2.0/24 to any port 50001 proto tcp
```

## BlueWallet

In BlueWallet, go to **Settings → Network → Electrum Server**, enter the LAN IP (something like `192.0.2.50`) and TCP port `50001`, leave the SSL port off or empty, and save. If it asks for local network access, allow it.
