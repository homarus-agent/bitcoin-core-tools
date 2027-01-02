#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=tor-bitcoin-lib.sh
source "$SCRIPT_DIR/tor-bitcoin-lib.sh"

usage() {
   cat <<'EOF'
Usage: sudo ./setup-rpc-onion.sh [options]

Create a Tor v3 onion service for Bitcoin Core RPC, add an rpcauth entry,
and print the onion address. Run ./setup-tor-bitcoin.sh first.

Options:
  --user USER           Unix user that runs bitcoind (default: $SUDO_USER)
  --conf PATH           bitcoin.conf path
                        (default: USER_HOME/.bitcoin/bitcoin.conf)
  --rpc-user NAME       rpcauth username to create (default: torrpc)
  --rpc-port PORT       Bitcoin Core RPC port (default: 8332)
  --service-dir DIR     Hidden service directory
                        (default: /var/lib/tor/bitcoin-rpc)
  -h, --help            Show this help

The script does not delete other onion services. It only replaces its own
marked HiddenService block in /etc/tor/torrc.
EOF
}

BTC_USER="${SUDO_USER:-}"
[[ "$BTC_USER" == "root" ]] && BTC_USER=""
CONF=""
RPC_USER="torrpc"
RPC_PORT="8332"
HS_DIR="/var/lib/tor/bitcoin-rpc"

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
      --rpc-user)
         [[ $# -ge 2 ]] || die "--rpc-user needs a value"
         RPC_USER="$2"
         shift 2
         ;;
      --rpc-user=*)
         RPC_USER="${1#*=}"
         shift
         ;;
      --rpc-port)
         [[ $# -ge 2 ]] || die "--rpc-port needs a value"
         RPC_PORT="$2"
         shift 2
         ;;
      --rpc-port=*)
         RPC_PORT="${1#*=}"
         shift
         ;;
      --service-dir)
         [[ $# -ge 2 ]] || die "--service-dir needs a value"
         HS_DIR="$2"
         shift 2
         ;;
      --service-dir=*)
         HS_DIR="${1#*=}"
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
require_commands getent realpath stat chown openssl
validate_user "$BTC_USER"

BTC_HOME="$(bitcoin_home "$BTC_USER")"
[[ -n "$BTC_HOME" && -d "$BTC_HOME" ]] || die "Could not determine home directory for $BTC_USER"
if [[ -z "$CONF" ]]; then
   CONF="$BTC_HOME/.bitcoin/bitcoin.conf"
fi
CONF="$(realpath -m -- "$CONF")"

[[ "$RPC_USER" =~ ^[A-Za-z0-9._-]+$ ]] ||
   die "Invalid --rpc-user '$RPC_USER' (use letters, digits, '.', '_', '-')."
if [[ ! "$RPC_PORT" =~ ^[0-9]+$ ]] || ((10#$RPC_PORT < 1 || 10#$RPC_PORT > 65535)); then
   die "Invalid --rpc-port: $RPC_PORT"
fi
RPC_PORT="$((10#$RPC_PORT))"
[[ "$HS_DIR" == /* ]] || die "--service-dir must be an absolute path."
HS_DIR="${HS_DIR%/}"
[[ -n "$HS_DIR" ]] || die "--service-dir cannot be /."

command -v tor >/dev/null 2>&1 ||
   die "Tor is not installed. Run ./setup-tor-bitcoin.sh first."
getent group debian-tor >/dev/null 2>&1 ||
   die "Group 'debian-tor' not found. Run ./setup-tor-bitcoin.sh first."
[[ -f /etc/tor/torrc ]] || die "/etc/tor/torrc not found."
[[ -f "$CONF" ]] || die "Bitcoin config not found: $CONF. Run ./setup-tor-bitcoin.sh first."
MAIN_VIEW="$(print_mainnet_config "$CONF")"

if ! grep -Eq '^server=1$' <<<"$MAIN_VIEW"; then
   die "bitcoin.conf does not enable server=1 for mainnet; run ./setup-tor-bitcoin.sh first."
fi

# RPC must listen on 127.0.0.1 for the onion service target to work.
if grep -Eq '^rpcbind=' <<<"$MAIN_VIEW"; then
   if ! grep -Eq '^rpcbind=127\.0\.0\.1$' <<<"$MAIN_VIEW"; then
      die "bitcoin.conf has mainnet rpcbind= lines but none is 127.0.0.1; onion RPC needs rpcbind=127.0.0.1."
   fi
fi

WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT

TORRC="/etc/tor/torrc"
BEGIN_BLOCK="# BEGIN tor-bitcoin: rpc onion"
END_BLOCK="# END tor-bitcoin: rpc onion"

TORRC_BAK="$(backup_file "$TORRC")"
[[ -n "$TORRC_BAK" ]] && info "Backed up Tor config to $TORRC_BAK"
CONF_BAK="$(backup_file "$CONF")"
[[ -n "$CONF_BAK" ]] && info "Backed up Bitcoin config to $CONF_BAK"

# Tor requires its hidden service directory to be owned by debian-tor.
if [[ -d "$HS_DIR" ]]; then
   hs_owner="$(stat -c '%U' "$HS_DIR")"
   if [[ "$hs_owner" != "debian-tor" ]]; then
      warn "Changing ownership of $HS_DIR from $hs_owner to debian-tor"
      chown -R debian-tor:debian-tor -- "$HS_DIR"
      chmod 700 -- "$HS_DIR"
   fi
fi

remove_block "$TORRC" "$WORK/torrc.1" "$BEGIN_BLOCK" "$END_BLOCK"

# Refuse to create a duplicate HiddenServiceDir outside our marked block.
if awk -v d="$HS_DIR" '
   /^[[:space:]]*HiddenServiceDir[[:space:]]+/ {
      line = $0
      sub(/^[[:space:]]*HiddenServiceDir[[:space:]]+/, "", line)
      sub(/[[:space:]]*(#.*)?$/, "", line)
      sub(/\/+$/, "", line)
      if (line == d) found = 1
   }
   END { exit(found ? 0 : 1) }
' "$WORK/torrc.1"; then
   die "An existing HiddenServiceDir for $HS_DIR is already present outside this script's block. Remove it or use --service-dir."
fi

{
   cat "$WORK/torrc.1"
   printf '\n%s\n' "$BEGIN_BLOCK"
   printf 'HiddenServiceDir %s\n' "$HS_DIR"
   printf '%s\n' 'HiddenServiceVersion 3'
   printf 'HiddenServicePort %s 127.0.0.1:%s\n' "$RPC_PORT" "$RPC_PORT"
   printf '%s\n' "$END_BLOCK"
} > "$WORK/torrc.new"

if ! validate_torrc "$WORK/torrc.new"; then
   die "Tor rejected the generated configuration; /etc/tor/torrc was not changed."
fi
replace_preserving "$WORK/torrc.new" "$TORRC"

ensure_rpcauth "$CONF" "$RPC_USER"

enable_tor
if ! restart_tor; then
   die "Tor failed to restart. Check: journalctl -u tor -e (or journalctl -u tor@default -e)"
fi

HOSTNAME_FILE="$HS_DIR/hostname"
for ((i = 0; i < 30; i++)); do
   [[ -s "$HOSTNAME_FILE" ]] && break
   sleep 1
done
if [[ ! -s "$HOSTNAME_FILE" ]]; then
   die "No onion hostname at $HOSTNAME_FILE yet. Check: journalctl -u tor -e (or journalctl -u tor@default -e)"
fi

ONION="$(cat -- "$HOSTNAME_FILE")"
cat <<EOF

RPC onion service is configured.

  Onion address: $ONION:$RPC_PORT
  RPC username:  $RPC_USER
  Service dir:   $HS_DIR

Restart Bitcoin Core if it was already running so it loads the rpcauth entry.

EOF

warn "Anyone with the onion address and RPC password can control your node. Keep both private."
