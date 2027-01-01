#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=tor-bitcoin-lib.sh
source "$SCRIPT_DIR/tor-bitcoin-lib.sh"

usage() {
   cat <<'EOF'
Usage: sudo ./verify-tor-bitcoin.sh [options]

Check that Tor and Bitcoin Core are configured for a Tor-only node.

Options:
  --user USER    Unix user that runs bitcoind (default: $SUDO_USER)
  --conf PATH    bitcoin.conf path
                 (default: USER_HOME/.bitcoin/bitcoin.conf)
  -h, --help     Show this help
EOF
}

BTC_USER="${SUDO_USER:-}"
[[ "$BTC_USER" == "root" ]] && BTC_USER=""
CONF=""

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
validate_user "$BTC_USER"

BTC_HOME="$(bitcoin_home "$BTC_USER")"
[[ -n "$BTC_HOME" && -d "$BTC_HOME" ]] || die "Could not determine home directory for $BTC_USER"
if [[ -z "$CONF" ]]; then
   CONF="$BTC_HOME/.bitcoin/bitcoin.conf"
fi
CONF="$(realpath -m -- "$CONF")"

FAIL=0
WARNS=0
ok() {
   printf '[ OK ] %s\n' "$*"
}
bad() {
   printf '[FAIL] %s\n' "$*"
   FAIL=$((FAIL + 1))
}
note() {
   printf '[WARN] %s\n' "$*"
   WARNS=$((WARNS + 1))
}

# Check traditional Unix permission bits for a specific user without
# switching users. ACLs/sandboxes are not considered, but this is a useful
# fallback when runuser behaves unexpectedly in a root script.
path_perm_allows() {
   local uid="$1" groups="$2" path="$3" kind="$4"
   local out fuid fgid mode mode3 digit
   out="$(stat -c '%u %g %a' -- "$path" 2>/dev/null)" || return 1
   read -r fuid fgid mode <<<"$out"
   if ((${#mode} >= 3)); then
      mode3="${mode: -3}"
   else
      mode3="$(printf '%03d' "$((10#$mode))")"
   fi
   if [[ "$uid" == "$fuid" ]]; then
      digit="${mode3:0:1}"
   elif [[ "$groups" == *" $fgid "* ]]; then
      digit="${mode3:1:1}"
   else
      digit="${mode3:2:1}"
   fi
   case "$kind" in
      r) (( (10#$digit & 4) != 0 )) ;;
      x) (( (10#$digit & 1) != 0 )) ;;
      *) return 1 ;;
   esac
}

can_read_as_user() {
   local user="$1" path="$2" uid groups dir part cur
   local -a parts
   [[ -e "$path" ]] || return 1
   uid="$(id -u "$user")"
   groups=" $(id -G "$user") "
   dir="$(dirname -- "$path")"
   if [[ "$dir" != "/" ]]; then
      IFS='/' read -r -a parts <<<"${dir#/}"
      cur=""
      for part in "${parts[@]}"; do
         [[ -n "$part" ]] || continue
         cur+="/$part"
         path_perm_allows "$uid" "$groups" "$cur" x || return 1
      done
   fi
   path_perm_allows "$uid" "$groups" "$path" r
}

printf 'Verifying Tor + Bitcoin Core setup for user %s\n' "$BTC_USER"
printf 'Bitcoin config: %s\n\n' "$CONF"

# ---------------------------------------------------------------------------
# Tor
# ---------------------------------------------------------------------------
info "Tor service and listeners"
if tor_active; then
   ok "Tor service is active"
else
   bad "Tor service is not active (check systemctl status tor / tor@default)"
fi

if command -v ss >/dev/null 2>&1; then
   listeners="$(ss -ltnH 2>/dev/null || true)"
   if [[ -n "$listeners" ]]; then
      addrs="$(awk '{print $4}' <<<"$listeners")"
      for port in 9050 9051; do
         if grep -qx "127.0.0.1:${port}" <<<"$addrs"; then
            ok "Port ${port} is bound to 127.0.0.1"
         else
            found="$(grep -E ":${port}$" <<<"$addrs" | tr '\n' ' ' || true)"
            bad "Port ${port} is not bound to 127.0.0.1 (found: ${found:-nothing})"
         fi
         exposed="$(grep -E ":${port}$" <<<"$addrs" | grep -vx "127.0.0.1:${port}" || true)"
         if [[ -n "$exposed" ]]; then
            note "Port ${port} is also bound on: $(tr '\n' ' ' <<<"$exposed")"
         fi
      done
   else
      note "Could not inspect listening sockets with ss."
   fi
else
   note "'ss' not installed; skipping listener checks."
fi

if id -nG "$BTC_USER" | grep -qw debian-tor; then
   ok "'$BTC_USER' is in group debian-tor"
else
   bad "'$BTC_USER' is NOT in group debian-tor"
fi

cookie_candidates=(
   /run/tor/control.authcookie
   /var/run/tor/control.authcookie
   /var/lib/tor/control_auth_cookie
)
existing_cookie=""
readable_cookie=""
cookie_check_mode=""

if command -v runuser >/dev/null 2>&1; then
   btc_primary_group="$(id -gn "$BTC_USER")"
   for c in "${cookie_candidates[@]}"; do
      [[ -e "$c" ]] || continue
      [[ -n "$existing_cookie" ]] || existing_cookie="$c"
      # Try normal runuser first; then explicitly include debian-tor in case
      # this runuser version does not apply supplementary groups for -u.
      if runuser -u "$BTC_USER" -- test -r "$c" 2>/dev/null ||
         runuser -u "$BTC_USER" -g "$btc_primary_group" -G debian-tor -- test -r "$c" 2>/dev/null; then
         readable_cookie="$c"
         cookie_check_mode="runuser"
         break
      fi
      # Some runuser builds/environments fail unexpectedly. The cookie is
      # still usable by bitcoind if the normal Unix mode bits allow it.
      if can_read_as_user "$BTC_USER" "$c"; then
         readable_cookie="$c"
         cookie_check_mode="mode bits"
         break
      fi
   done
else
   for c in "${cookie_candidates[@]}"; do
      [[ -e "$c" ]] || continue
      [[ -n "$existing_cookie" ]] || existing_cookie="$c"
      if can_read_as_user "$BTC_USER" "$c"; then
         readable_cookie="$c"
         cookie_check_mode="mode bits"
         break
      fi
   done
fi

if [[ -n "$readable_cookie" ]]; then
   if [[ "$cookie_check_mode" == "runuser" ]]; then
      ok "'$BTC_USER' can read $readable_cookie"
   else
      ok "file permissions allow '$BTC_USER' to read $readable_cookie (direct runuser probe was unreliable)"
   fi
elif [[ -z "$existing_cookie" ]]; then
   note "Tor control cookie file not found in the usual locations."
else
   bad "'$BTC_USER' cannot read $existing_cookie"
   stat -c '       %n: owner=%U group=%G mode=%a' \
      "$(dirname -- "$existing_cookie")" "$existing_cookie" 2>/dev/null || true
   printf '       groups for %s: ' "$BTC_USER"
   id -nG "$BTC_USER" 2>/dev/null || true
fi

# ---------------------------------------------------------------------------
# bitcoin.conf
# ---------------------------------------------------------------------------
info "Bitcoin configuration (mainnet view)"
if [[ ! -f "$CONF" ]]; then
   bad "bitcoin.conf not found: $CONF"
else
   MAIN_VIEW="$(print_mainnet_config "$CONF")"

   onlynet_lines="$(grep -E '^onlynet=' <<<"$MAIN_VIEW" || true)"
   if [[ -n "$onlynet_lines" ]] &&
      ! grep -vqx 'onlynet=onion' <<<"$onlynet_lines"; then
      ok "onlynet=onion is set"
   else
      bad "onlynet=onion is not set (clearnet peers may be allowed)"
   fi

   if grep -qx 'proxy=127.0.0.1:9050' <<<"$MAIN_VIEW"; then
      ok "proxy=127.0.0.1:9050 is set"
   else
      note "proxy=127.0.0.1:9050 is not set"
   fi
   if grep -qx 'listenonion=1' <<<"$MAIN_VIEW"; then
      ok "listenonion=1 is set"
   else
      bad "listenonion=1 is not set"
   fi
   if grep -qx 'server=1' <<<"$MAIN_VIEW"; then
      ok "server=1 is set"
   else
      note "server=1 is not set (local RPC disabled)"
   fi

   bind_lines="$(grep -E '^bind=' <<<"$MAIN_VIEW" || true)"
   if [[ -z "$bind_lines" ]]; then
      note "No mainnet bind= line; Bitcoin Core may listen on all interfaces."
   elif grep -Eq '^bind=(0\.0\.0\.0|::|\[::\]|\*)$' <<<"$bind_lines"; then
      note "A mainnet bind= line listens on all interfaces."
   else
      ok "bind= lines are restricted: $(tr '\n' ' ' <<<"$bind_lines")"
   fi

   if grep -qx 'upnp=0' <<<"$MAIN_VIEW" &&
      grep -qx 'natpmp=0' <<<"$MAIN_VIEW"; then
      ok "upnp=0 and natpmp=0 are set"
   else
      note "upnp=0 and natpmp=0 are not both set"
   fi
fi

# ---------------------------------------------------------------------------
# Tor SOCKS connectivity
# ---------------------------------------------------------------------------
info "Tor SOCKS connectivity"
if command -v curl >/dev/null 2>&1; then
   resp="$(curl -sS --max-time 25 --socks5-hostname 127.0.0.1:9050 \
      https://check.torproject.org/api/ip 2>/dev/null || true)"
   if grep -Eq '"IsTor"[[:space:]]*:[[:space:]]*true' <<<"$resp"; then
      ok "Tor SOCKS works: $resp"
   else
      note "Could not confirm Tor bootstrap via check.torproject.org (Tor may still be starting)."
   fi
else
   note "curl not installed; skipping Tor connectivity test."
fi

# ---------------------------------------------------------------------------
# Bitcoin Core RPC checks
# ---------------------------------------------------------------------------
info "Bitcoin Core state"
BTC_CLI="$(runuser -u "$BTC_USER" -- sh -c 'command -v bitcoin-cli' 2>/dev/null || true)"
if [[ -z "$BTC_CLI" ]]; then
   note "bitcoin-cli not found for $BTC_USER; skipping RPC checks."
else
   if runuser -u "$BTC_USER" -- "$BTC_CLI" -conf="$CONF" getnetworkinfo >/dev/null 2>&1; then
      netinfo="$(runuser -u "$BTC_USER" -- "$BTC_CLI" -conf="$CONF" getnetworkinfo 2>/dev/null || true)"
      if grep -Eq '\.onion' <<<"$netinfo"; then
         ok "Node advertises an .onion local address"
      else
         note "No .onion local address in getnetworkinfo yet"
      fi

      peers="$(runuser -u "$BTC_USER" -- "$BTC_CLI" -conf="$CONF" getpeerinfo 2>/dev/null || true)"
      if [[ -n "$peers" ]]; then
         if grep -Eq '"network"[[:space:]]*:[[:space:]]*"(ipv4|ipv6)"' <<<"$peers"; then
            bad "Non-onion (IPv4/IPv6) peers found in getpeerinfo"
         else
            ok "No IPv4/IPv6 peers in getpeerinfo"
         fi
         if grep -Eq '"network"[[:space:]]*:[[:space:]]*"onion"' <<<"$peers"; then
            ok "Onion peers connected"
         else
            note "No onion peers connected yet"
         fi
      else
         note "No peer information returned yet"
      fi
   else
      note "Could not query bitcoind as $BTC_USER (not running, or RPC/cookie not reachable yet)."
   fi
fi

printf '\n'
if ((FAIL > 0)); then
   printf 'Result: %d failure(s), %d warning(s).\n' "$FAIL" "$WARNS"
   exit 1
fi
printf 'Result: all critical checks passed (%d warning(s)).\n' "$WARNS"
