# Electrum Server in Rust  

https://github.com/romanz/electrs

Start Electrum with these options, after closing any copy that's already open:

```bash
#!/usr/bin/env bash
# Connect Electrum to the local electrs server only, without SSL.
set -euo pipefail

# --oneserver stops Electrum from also connecting to public servers
# If you use an AppImage, replace "electrum" with its full path
electrum --oneserver --server 127.0.0.1:50001:t
```

Run it with `bash start-electrum.sh`, and use it every time you open the wallet.

In the app, you can check this under the network settings (click the status dot in the bottom-right corner): the server should be `127.0.0.1:50001:t`, with automatic server selection turned off. Choosing the server there alone isn't enough, because Electrum still contacts other servers for block headers unless `oneserver` is on.

Wait until electrs has finished indexing before expecting it to connect. If Electrum runs on a different computer, `127.0.0.1` won't reach it. In that case, run this on that computer first and leave it open (replace `SERVER_IP` with your server's address):

```bash
#!/usr/bin/env bash
# Forward local port 50001 to electrs on the server over SSH.
ssh -N -L 50001:127.0.0.1:50001 user@SERVER_IP
```



```bash
# Adjust the subnet to match your LAN, e.g. 192.168.0.0/24
sudo ufw allow from 192.168.1.0/24 to any port 50001 proto tcp
```

## Donations

If you find this project useful, you can support its development with Bitcoin.

```
bc1q6jskxdgjevhs407gw0th2k3tkzg092hsymu72d
```

Scan or tap:

![Bitcoin donation QR code](bc1q6jskxdgjevhs407gw0th2k3tkzg092hsymu72d.png)

## Disclaimer

Educational software, provided as-is with no warranties. Use at your own risk.