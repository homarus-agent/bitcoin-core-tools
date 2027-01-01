#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=tor-bitcoin-lib.sh
source "$SCRIPT_DIR/tor-bitcoin-lib.sh"

usage() {
   cat <<'EOF'
Usage: sudo ./setup-tor-bitcoin.sh [options]

Configure the local Tor daemon and Bitcoin Core for a Tor-only node.

Options:
  --user USER          Unix user that runs bitcoind (default: $SUDO_USER)
  --conf PATH          bitcoin.conf path
                       (default: USER_HOME/.bitcoin/bitcoin.conf)
  --lan-ip IP          Also accept inbound P2P connections on this LAN IP
  --lan-rpc CIDR       Allow RPC from CIDR on the LAN
                       (requires --lan-ip and --rpc-user)
  --rpc-user NAME      Create an rpcauth entry for NAME
  -h, --help           Show this help

The script is idempotent for its managed settings. Re-running it rewrites the
managed block in bitcoin.conf; re-run without --lan-* to return to a strict
localhost-only Tor node.
EOF
}

BTC_USER="${SUDO_USER:-}"
[[ "$BTC_USER" == "root" ]] && BTC_USER=""
CONF=""
LAN_IP=""
LAN_RPC_CIDR=""
RPC_USER=""

while (($#)); do
   case "$1" in
      --user)
         [[ $# -ge 2 ]] || die "--user needs a value"
         BTC_USER="$2"
         shift 2
         ;;
      --user=*)
         BTC_USER="${1#*=}"
         shift
         ;;
      --conf)
         [[ $# -ge 2 ]] || die "--conf needs a value"
         CONF="$2"
         shift 2
         ;;
      --conf=*)
         CONF="${1#*=}"
         shift
         ;;
      --lan-ip)
         [[ $# -ge 2 ]] || die "--lan-ip needs a value"
         LAN_IP="$2"
         shift 2
         ;;
      --lan-ip=*)
         LAN_IP="${1#*=}"
         shift
         ;;
      --lan-rpc)
         [[ $# -ge 2 ]] || die "--lan-rpc needs a CIDR"
         LAN_RPC_CIDR="$2"
         shift 2
         ;;
      --lan-rpc=*)
         LAN_RPC_CIDR="${1#*=}"
         shift
         ;;
      --rpc-user)
         [[ $# -ge 2 ]] || die "--rpc-user needs a value"
         RPC_USER="$2"
         shift 2
         ;;
      --rpc-user=*)
         RPC_USER="${1#*=}"
         shift
         ;;
      -h|--help)
         usage
         exit 0
         ;;
      *)
         die "Unknown option: $1 (see --help)"
         ;;
   esac
done

need_root
require_debian_systemd
require_commands getent usermod realpath

[[ -n "$BTC_USER" ]] ||
   die "Specify the Bitcoin user with --user <name> (or invoke the script via sudo as that user)."
validate_user "$BTC_USER"

BTC_HOME="$(bitcoin_home "$BTC_USER")"
[[ -n "$BTC_HOME" && -d "$BTC_HOME" ]] || die "Could not determine home directory for $BTC_USER"
if [[ -z "$CONF" ]]; then
   CONF="$BTC_HOME/.bitcoin/bitcoin.conf"
fi
CONF="$(realpath -m -- "$CONF")"

if [[ -n "$LAN_IP" ]]; then
   valid_ipv4 "$LAN_IP" || die "Invalid --lan-ip: $LAN_IP"
   [[ "$LAN_IP" != "0.0.0.0" && "$LAN_IP" != 127.* ]] ||
      die "--lan-ip must be a LAN address, not $LAN_IP"
fi
if [[ -n "$LAN_RPC_CIDR" ]]; then
   [[ -n "$LAN_IP" ]] || die "--lan-rpc requires --lan-ip"
   valid_cidr "$LAN_RPC_CIDR" || die "Invalid --lan-rpc CIDR: $LAN_RPC_CIDR"
   [[ -n "$RPC_USER" ]] || die "--lan-rpc requires --rpc-user NAME so RPC is protected by rpcauth"
fi
if [[ -n "$RPC_USER" ]]; then
   [[ "$RPC_USER" =~ ^[A-Za-z0-9._-]+$ ]] ||
      die "Invalid --rpc-user: $RPC_USER"
   command -v openssl >/dev/null 2>&1 ||
      die "openssl is required for --rpc-user (install openssl first)."
fi

# Install Tor if it is missing. The debian-tor group is created by the package.
if ! command -v tor >/dev/null 2>&1 || ! getent group debian-tor >/dev/null 2>&1; then
   info "Installing Tor..."
   apt-get update
   DEBIAN_FRONTEND=noninteractive apt-get install -y tor
fi
command -v tor >/dev/null 2>&1 || die "Tor is still not installed."
getent group debian-tor >/dev/null 2>&1 || die "Group 'debian-tor' not found after installing Tor."
[[ -f /etc/tor/torrc ]] || die "/etc/tor/torrc not found."

WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT

# Create the config if needed before changing Tor or group membership.
ensure_bitcoin_conf_file "$CONF" "$BTC_USER"

# ---------------------------------------------------------------------------
# Tor configuration
# ---------------------------------------------------------------------------
TORRC="/etc/tor/torrc"
BEGIN_TOR="# BEGIN tor-bitcoin: tor settings"
END_TOR="# END tor-bitcoin: tor settings"

TORRC_BAK="$(backup_file "$TORRC")"
[[ -n "$TORRC_BAK" ]] && info "Backed up Tor config to $TORRC_BAK"

remove_block "$TORRC" "$WORK/torrc.1" "$BEGIN_TOR" "$END_TOR"
strip_active_keys "$WORK/torrc.1" "$WORK/torrc.2" \
   SocksPort ControlPort CookieAuthentication CookieAuthFileGroupReadable

{
   cat "$WORK/torrc.2"
   printf '\n%s\n' "$BEGIN_TOR"
   printf '%s\n' 'SocksPort 127.0.0.1:9050'
   printf '%s\n' 'ControlPort 127.0.0.1:9051'
   printf '%s\n' 'CookieAuthentication 1'
   printf '%s\n' 'CookieAuthFileGroupReadable 1'
   printf '%s\n' "$END_TOR"
} > "$WORK/torrc.new"

if ! validate_torrc "$WORK/torrc.new"; then
   die "Tor rejected the generated configuration; /etc/tor/torrc was not changed."
fi
replace_preserving "$WORK/torrc.new" "$TORRC"

# Let the Bitcoin user read the Tor control cookie.
GROUP_ADDED=0
if ! id -nG "$BTC_USER" | grep -qw debian-tor; then
   usermod -aG debian-tor "$BTC_USER"
   GROUP_ADDED=1
fi

# ---------------------------------------------------------------------------
# Bitcoin Core configuration
# ---------------------------------------------------------------------------
CONF_BAK="$(backup_file "$CONF")"
[[ -n "$CONF_BAK" ]] && info "Backed up Bitcoin config to $CONF_BAK"

BEGIN_BTC="# BEGIN tor-bitcoin: core settings"
END_BTC="# END tor-bitcoin: core settings"

remove_block "$CONF" "$WORK/btc.1" "$BEGIN_BTC" "$END_BTC"
filter_mainnet_keys "$WORK/btc.1" "$WORK/btc.2" \
   server proxy onion onlynet listen listenonion bind torcontrol \
   upnp natpmp discover rpcbind rpcallowip

{
   cat "$WORK/btc.2"
   printf '\n%s\n' "$BEGIN_BTC"
   printf '%s\n' '[main]'
   printf '%s\n' 'server=1'
   printf '%s\n' 'proxy=127.0.0.1:9050'
   printf '%s\n' 'onlynet=onion'
   printf '%s\n' 'listen=1'
   printf '%s\n' 'listenonion=1'
   printf '%s\n' 'bind=127.0.0.1'
   if [[ -n "$LAN_IP" ]]; then
      printf 'bind=%s\n' "$LAN_IP"
   fi
   printf '%s\n' 'torcontrol=127.0.0.1:9051'
   printf '%s\n' 'upnp=0'
   printf '%s\n' 'natpmp=0'
   printf '%s\n' 'discover=0'
   printf '%s\n' 'rpcbind=127.0.0.1'
   printf '%s\n' 'rpcallowip=127.0.0.1'
   if [[ -n "$LAN_RPC_CIDR" ]]; then
      printf 'rpcbind=%s\n' "$LAN_IP"
      printf 'rpcallowip=%s\n' "$LAN_RPC_CIDR"
   fi
   printf '%s\n' "$END_BTC"
} > "$WORK/btc.new"

replace_preserving "$WORK/btc.new" "$CONF"

if [[ -n "$RPC_USER" ]]; then
   ensure_rpcauth "$CONF" "$RPC_USER"
fi

# ---------------------------------------------------------------------------
# Restart Tor and summarize
# ---------------------------------------------------------------------------
enable_tor
if ! restart_tor; then
   die "Tor failed to restart. Check: journalctl -u tor -e (or journalctl -u tor@default -e)"
fi

if wait_for_loopback_port 9051 20; then
   info "Tor control port 127.0.0.1:9051 is up."
else
   warn "Tor control port 127.0.0.1:9051 did not open within 20 seconds; check the Tor journal."
fi
if wait_for_loopback_port 9050 20; then
   info "Tor SOCKS port 127.0.0.1:9050 is up."
else
   warn "Tor SOCKS port 127.0.0.1:9050 did not open within 20 seconds; check the Tor journal."
fi

cat <<EOF

Done.

  Bitcoin config: $CONF
  Tor config:     $TORRC

EOF

if ((GROUP_ADDED == 1)); then
   warn "Added '$BTC_USER' to group 'debian-tor'."
   echo "Log out and back in, or reboot, so the new group membership applies to your login session."
   echo "If bitcoind runs under systemd, restart it after the group change:"
   echo "  sudo systemctl restart bitcoind"
else
   echo "'$BTC_USER' is already in group 'debian-tor'."
fi

cat <<EOF

Next steps:
  1. Restart Bitcoin Core:
       sudo systemctl restart bitcoind
     or, if you start it manually:
       bitcoin-cli stop && bitcoind -daemon
  2. Wait for Tor to bootstrap and Bitcoin Core to create its onion service.
  3. Verify the setup:
       sudo $SCRIPT_DIR/verify-tor-bitcoin.sh --user $BTC_USER --conf $CONF

EOF

if [[ -n "$LAN_IP" && -z "$LAN_RPC_CIDR" ]]; then
   echo "LAN P2P inbound is enabled on $LAN_IP:8333."
   echo "Open TCP 8333 to your LAN only in your firewall. On a second LAN node run:"
   echo "  addnode=$LAN_IP:8333"
   echo
fi
if [[ -n "$LAN_RPC_CIDR" ]]; then
   warn "LAN RPC is enabled on $LAN_IP:8332 for $LAN_RPC_CIDR."
   echo "RPC is unencrypted HTTP and does not use TLS. Use it only on a trusted LAN,"
   echo "and keep the rpcauth credentials private."
   echo
fi
