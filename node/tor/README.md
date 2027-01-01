# Tor-only Bitcoin Core setup

This is a self-contained Tor-only node setup for Debian/Ubuntu with systemd
and the distribution `tor` package (`debian-tor` group).

## What it does

- Makes outbound Bitcoin P2P **Tor-only** with `proxy=127.0.0.1:9050` and
  `onlynet=onion`. Bitcoin Core will not make direct IPv4/IPv6 clearnet P2P
  connections.
- Binds Bitcoin Core's P2P listener to `127.0.0.1` by default, so Tor can reach
  it for the onion service while no clearnet P2P listener is exposed.
- Enables Tor's control port on `127.0.0.1:9051` with cookie authentication and
  adds the bitcoind user to `debian-tor`, so Bitcoin Core can create its own
  v3 onion service (`listenonion=1`).
- Disables UPnP, NAT-PMP, and local address discovery.
- Keeps RPC bound to localhost by default.
- Supports optional **inbound LAN** P2P and RPC without allowing outbound
  clearnet connections.
- Supports an optional Tor onion service for remote RPC with generated
  `rpcauth` credentials.
- Backs up configs and validates `torrc` before installing it.
- Does **not** overwrite `/etc/tor/torrc`, delete existing onion services, or
  enable `DataDirectoryGroupReadable`.

## Files

| File | Purpose |
|---|---|
| `setup-tor-bitcoin.sh` | Main setup: installs/configures Tor and writes the managed Tor-only block in `bitcoin.conf` |
| `setup-rpc-onion.sh` | Optional: creates a Tor onion service for RPC and adds an `rpcauth` user |
| `verify-tor-bitcoin.sh` | Checks Tor listeners, cookie permissions, config, peers, and onion address |
| `setup-ufw-lan.sh` | Resets UFW and installs LAN-only rules for SSH, P2P, RPC, and extra ports |
| `tor-bitcoin-lib.sh` | Shared shell helpers sourced by the scripts |
| `bitcoin.conf.example` | Reference Tor-only `bitcoin.conf` |
| `torrc.example` | Reference Tor settings |

Scripts are executable; run them from this directory.

## Quick start: strict Tor-only node

Use the Linux user that runs `bitcoind` as `--user`:

```bash
chmod +x setup-tor-bitcoin.sh setup-rpc-onion.sh verify-tor-bitcoin.sh

sudo ./setup-tor-bitcoin.sh --user bitcoin
```

If `bitcoin.conf` does not exist, the script creates
`~bitcoin/.bitcoin/bitcoin.conf` owned by that user with mode `600`. To use a
different config path, pass `--conf /path/to/bitcoin.conf`.

After the script finishes:

1. Log out and back in, or reboot, if the script says it added the user to
   `debian-tor` (an already-running login session may not have the new group).
2. Restart Bitcoin Core:
   ```bash
   sudo systemctl restart bitcoind
   # or, if running manually:
   bitcoin-cli stop && bitcoind -daemon
   ```
3. Wait for Tor to bootstrap (initial connections over Tor can take a while).
4. Verify:
   ```bash
   sudo ./verify-tor-bitcoin.sh --user bitcoin
   ```

Expected `bitcoin.conf` core settings (the script writes this block under
`[main]`):

```ini
[main]
server=1
proxy=127.0.0.1:9050
onlynet=onion
listen=1
listenonion=1
bind=127.0.0.1
torcontrol=127.0.0.1:9051
upnp=0
natpmp=0
discover=0
rpcbind=127.0.0.1
rpcallowip=127.0.0.1
```

Tor settings written to `/etc/tor/torrc`:

```text
SocksPort 127.0.0.1:9050
ControlPort 127.0.0.1:9051
CookieAuthentication 1
CookieAuthFileGroupReadable 1
```

## Optional: LAN wallets or a second node

Bitcoin Core does not have a built-in “Tor for WAN but direct IPv4 for LAN”
outbound mode. This setup keeps **outbound** P2P Tor-only and allows **inbound**
LAN connections by binding an additional listener to your LAN IP.

```bash
sudo ./setup-tor-bitcoin.sh --user bitcoin --lan-ip 192.0.2.50
```

- Adds `bind=192.0.2.50` while keeping `bind=127.0.0.1` for Tor.
- Open TCP 8333 to your LAN only in your firewall, for example:
  ```bash
  sudo ufw allow from 192.0.2.0/24 to any port 8333 proto tcp
  ```
- The Tor-only node will not initiate outbound connections to other LAN nodes
  because of `onlynet=onion`. On the second node, connect inbound to this node:
  ```bash
  addnode=192.0.2.50:8333
  ```

### Optional LAN RPC

RPC is unencrypted HTTP. Only enable it on a trusted LAN and always use
`rpcauth`:

```bash
sudo ./setup-tor-bitcoin.sh \
  --user bitcoin \
  --lan-ip 192.0.2.50 \
  --lan-rpc 192.0.2.0/24 \
  --rpc-user wallet
```

- Adds `rpcbind=127.0.0.1`, `rpcbind=192.0.2.50`,
  `rpcallowip=127.0.0.1`, and `rpcallowip=192.0.2.0/24`.
- Generates an `rpcauth` entry for `wallet` and prints the password **once**.
  Save it immediately; it is not stored in `bitcoin.conf`.
- Open TCP 8332 to the LAN only if needed:
  ```bash
  sudo ufw allow from 192.0.2.0/24 to any port 8332 proto tcp
  ```
- Restart Bitcoin Core after the change.

Re-running `setup-tor-bitcoin.sh` without `--lan-ip` / `--lan-rpc` resets the
node to strict localhost-only Tor settings. `rpcauth` entries are not removed.

## Optional: RPC over a Tor onion service

If you need remote wallet RPC (or something like Fully Noded) without exposing
RPC on the LAN:

```bash
sudo ./setup-rpc-onion.sh --user bitcoin --rpc-user torrpc
```

- Adds a marked `HiddenServiceDir /var/lib/tor/bitcoin-rpc` block to
  `/etc/tor/torrc` with port `8332 -> 127.0.0.1:8332`.
- Generates `rpcauth` credentials for the RPC user if not already present.
- Restarts Tor and prints the `.onion` address.
- Does not delete other onion services or regenerate existing credentials.
- Restart Bitcoin Core after credentials are added.

Use `--rpc-port`, `--service-dir`, or `--conf` to override the defaults. Keep
the onion address and RPC password private: together they allow full node RPC
control.

## Optional: firewall for LAN nodes and wallets

`setup-ufw-lan.sh` resets UFW and builds a clean LAN-only profile:

```bash
# Dry run first to inspect every command:
./setup-ufw-lan.sh --lan-cidr 192.0.2.0/24 \
  --block-host 192.0.2.1 \
  --extra 50001/tcp --extra 9090/tcp --dry-run

# Apply it:
sudo ./setup-ufw-lan.sh --lan-cidr 192.0.2.0/24 \
  --block-host 192.0.2.1 \
  --extra 50001/tcp --extra 9090/tcp
```

In that example `192.0.2.1` is the router. The deny rule is placed before
the LAN allow rules, so it blocks new inbound connections from the router
itself to any service on this machine (including if the router SNATs forwarded
traffic to its own IP). It does not replace the default deny policy: most port
forwards preserve the original external source IP, and those packets are
already rejected because the allow rules only match `192.0.2.0/24`. Keep the
`--block-host` rule only while you do not need the router to initiate
connections to this host; SSH from `192.0.2.0/24` is allowed by the later
rule, but any traffic sourced from `192.0.2.1` itself is denied first.

To check for unknown port forwards from the router, run this from outside your
LAN (for example, a phone on cellular data or another network):

```bash
nmap -Pn -p 22,8332,8333,9090,18332,18333,50001 <your-public-IP>
```

Every listed port should report `closed` or `filtered`. If UPnP is enabled on
the router, you can also inspect its mappings from the LAN:

```bash
upnpc -l
```

Default result:

- Default deny incoming, allow outgoing, deny routed.
- All IPv6 inbound and outbound denied (outbound can be kept with
  `--allow-ipv6-out`).
- SSH rate-limited from the LAN (port 22/tcp).
- Bitcoin P2P `8333/tcp` and RPC `8332/tcp` allowed only from the LAN.
- Any extra services must be added explicitly with `--extra PORT[/tcp|udp]`.
- Use `--no-rpc` if you do not want LAN RPC.
- Use `--block-host IP` before the allow rules if you want to block a specific
  LAN host; for example `--block-host 192.0.2.1`.

Important: the P2P and RPC firewall rules only work if Bitcoin Core is also
configured to listen on the LAN:

```bash
sudo ./setup-tor-bitcoin.sh --user bitcoin \
  --lan-ip 192.0.2.50 \
  --lan-rpc 192.0.2.0/24 \
  --rpc-user wallet
```

RPC is unencrypted HTTP. Use `rpcauth`, keep RPC inside a trusted LAN, and
restrict it to a single wallet IP where possible. The script does not keep
the old testnet rules (`18333`, `18332`) or `9090`/`50001` unless you add them
with `--extra`.

## Verify manually

```bash
# Tor listeners should be on loopback only
ss -ltnp | grep -E '9050|9051|8333|8332'

# Tor SOCKS connectivity
curl --socks5-hostname 127.0.0.1:9050 https://check.torproject.org/api/ip

# Bitcoin Core
bitcoin-cli getnetworkinfo
bitcoin-cli getpeerinfo
```

Look for:

- Tor's SOCKS and control ports bound to `127.0.0.1`, not `0.0.0.0`.
- An `.onion` local address in `getnetworkinfo`.
- Only `"network": "onion"` peers in `getpeerinfo` (no IPv4/IPv6 peers).
- `"IsTor": true` in the `check.torproject.org` response.

If Bitcoin Core cannot create its onion service, check:

```bash
sudo journalctl -u tor -e
# or: sudo journalctl -u tor@default -e
sudo tail -n 100 /home/bitcoin/.bitcoin/debug.log
ls -l /run/tor/control.authcookie
id bitcoin
```

## Backups and rollback

Every modified config gets a timestamped backup next to it:

```text
/etc/tor/torrc.bak-YYYYMMDD-HHMMSS-PID
/home/bitcoin/.bitcoin/bitcoin.conf.bak-YYYYMMDD-HHMMSS-PID
```

To roll back, copy the desired backup over the live file, restart Tor, and
restart Bitcoin Core. Do not delete `/var/lib/tor/bitcoin-rpc` if you want to
keep the same RPC onion address.

## Notes and limitations

- These scripts assume Debian/Ubuntu with systemd and the `debian-tor` group
  created by the `tor` package.
- `setup-tor-bitcoin.sh` rewrites active `SocksPort`, `ControlPort`,
  `CookieAuthentication`, and `CookieAuthFileGroupReadable` lines in
  `/etc/tor/torrc`, and removes old active values for the core Bitcoin keys it
  manages, then re-adds its marked block. Unrelated settings and existing
  HiddenService entries are preserved. Backups are always made first.
- `bitcoin.conf` may be flat or use network sections such as `[main]` and
  `[test]`. The scripts replace managed keys only in the global section and
  `[main]`, then write the managed block under `[main]`; settings in `[test]`,
  `[testnet4]`, `[signet]`, and `[regtest]` are left alone. `rpcauth` entries
  are also written under `[main]` so they apply to mainnet.
- Tor is configured as a client, not a relay or exit.
- Initial block download over Tor is slower than over clearnet; that is expected.
- The RPC onion service is only as safe as the RPC credentials and the machine
  holding them. Use a dedicated strong password and consider a dedicated RPC
  user rather than reusing one across wallets.
