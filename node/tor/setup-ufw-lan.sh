#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=tor-bitcoin-lib.sh
source "$SCRIPT_DIR/tor-bitcoin-lib.sh"

usage() {
   cat <<'EOF'
Usage: sudo ./setup-ufw-lan.sh [options]

Reset UFW and install a LAN-only firewall profile for a Tor-only Bitcoin Core
node. Only the listed incoming LAN ports are allowed; everything else is denied.

Default rules:
  - default deny incoming, allow outgoing, deny routed
  - deny all IPv6 inbound and outbound (use --allow-ipv6-out to keep IPv6 outbound)
  - SSH (22/tcp), rate-limited, from the LAN
  - Bitcoin P2P (8333/tcp) from the LAN
  - Bitcoin RPC (8332/tcp) from the LAN (use --no-rpc to omit it)

Options:
  --lan-cidr CIDR       LAN subnet allowed to reach services
                        (default: 192.0.2.0/24)
  --ssh-cidr CIDR       Source allowed for SSH (default: same as --lan-cidr)
  --ssh-port PORT       SSH port (default: 22)
  --p2p-port PORT       Bitcoin P2P port (default: 8333)
  --rpc-port PORT       Bitcoin RPC port (default: 8332)
  --no-rpc              Do not open the Bitcoin RPC port from the LAN
  --extra PORT[/tcp|udp]
                        Allow another port from the LAN; repeatable.
                        Example: --extra 50001/tcp --extra 9090/tcp
  --block-host IP       Deny all inbound from this IPv4 host before the allow
                        rules; repeatable. Example: --block-host 192.0.2.1
  --allow-ipv6-out      Do not add the deny-all IPv6 outbound rule
  --dry-run             Print the UFW commands without changing anything
  --yes                 Skip the confirmation prompt
  -h, --help            Show this help

Important:
  The P2P and RPC rules are only effective if Bitcoin Core is configured to
  listen on the LAN. Run setup-tor-bitcoin.sh with --lan-ip and
  --lan-rpc CIDR --rpc-user NAME for that.
EOF
}

LAN_CIDR="192.0.2.0/24"
SSH_CIDR=""
SSH_PORT="22"
P2P_PORT="8333"
RPC_PORT="8332"
OPEN_RPC=1
ALLOW_IPV6_OUT=0
DRY_RUN=0
ASSUME_YES=0
BLOCK_HOSTS=()
EXTRA_SPECS=()

while (($#)); do
   case "$1" in
      --lan-cidr)
         [[ $# -ge 2 ]] || die "--lan-cidr needs a value"
         LAN_CIDR="$2"
         shift 2
         ;;
      --lan-cidr=*)
         LAN_CIDR="${1#*=}"
         shift
         ;;
      --ssh-cidr)
         [[ $# -ge 2 ]] || die "--ssh-cidr needs a value"
         SSH_CIDR="$2"
         shift 2
         ;;
      --ssh-cidr=*)
         SSH_CIDR="${1#*=}"
         shift
         ;;
      --ssh-port)
         [[ $# -ge 2 ]] || die "--ssh-port needs a value"
         SSH_PORT="$2"
         shift 2
         ;;
      --ssh-port=*)
         SSH_PORT="${1#*=}"
         shift
         ;;
      --p2p-port)
         [[ $# -ge 2 ]] || die "--p2p-port needs a value"
         P2P_PORT="$2"
         shift 2
         ;;
      --p2p-port=*)
         P2P_PORT="${1#*=}"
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
      --no-rpc)
         OPEN_RPC=0
         shift
         ;;
      --extra)
         [[ $# -ge 2 ]] || die "--extra needs a value"
         EXTRA_SPECS+=("$2")
         shift 2
         ;;
      --extra=*)
         EXTRA_SPECS+=("${1#*=}")
         shift
         ;;
      --block-host)
         [[ $# -ge 2 ]] || die "--block-host needs a value"
         BLOCK_HOSTS+=("$2")
         shift 2
         ;;
      --block-host=*)
         BLOCK_HOSTS+=("${1#*=}")
         shift
         ;;
      --allow-ipv6-out)
         ALLOW_IPV6_OUT=1
         shift
         ;;
      --dry-run)
         DRY_RUN=1
         shift
         ;;
      --yes)
         ASSUME_YES=1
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

if ((DRY_RUN == 0)); then
   need_root
   require_commands ufw
fi

valid_port() {
   [[ "$1" =~ ^[0-9]+$ ]] && ((10#$1 >= 1 && 10#$1 <= 65535))
}

valid_cidr "$LAN_CIDR" || die "Invalid --lan-cidr: $LAN_CIDR"
[[ -n "$SSH_CIDR" ]] || SSH_CIDR="$LAN_CIDR"
valid_cidr "$SSH_CIDR" || die "Invalid --ssh-cidr: $SSH_CIDR"

valid_port "$SSH_PORT" || die "Invalid --ssh-port: $SSH_PORT"
valid_port "$P2P_PORT" || die "Invalid --p2p-port: $P2P_PORT"
valid_port "$RPC_PORT" || die "Invalid --rpc-port: $RPC_PORT"
SSH_PORT="$((10#$SSH_PORT))"
P2P_PORT="$((10#$P2P_PORT))"
RPC_PORT="$((10#$RPC_PORT))"

for host in "${BLOCK_HOSTS[@]}"; do
   valid_ipv4 "$host" || die "Invalid --block-host: $host"
done

# Normalize extras into "port/proto" pairs before doing anything destructive.
EXTRA_RULES=()
for spec in "${EXTRA_SPECS[@]}"; do
   if [[ "$spec" == */* ]]; then
      port="${spec%/*}"
      proto="${spec#*/}"
   else
      port="$spec"
      proto="tcp"
   fi
   valid_port "$port" || die "Invalid port in --extra: $spec"
   [[ "$proto" == "tcp" || "$proto" == "udp" ]] ||
      die "Invalid protocol in --extra '$spec' (use PORT/tcp or PORT/udp)"
   EXTRA_RULES+=("$((10#$port))/$proto")
done

run_ufw() {
   if ((DRY_RUN == 1)); then
      printf 'ufw'
      printf ' %q' "$@"
      printf '\n'
   else
      ufw "$@"
   fi
}

if ((ASSUME_YES == 0 && DRY_RUN == 0)); then
   cat <<EOF
This will RESET the current UFW rules and install a LAN-only profile:
  LAN subnet:        $LAN_CIDR
  SSH:               ${SSH_PORT}/tcp from $SSH_CIDR (rate-limited)
  Bitcoin P2P:       ${P2P_PORT}/tcp from $LAN_CIDR
  Bitcoin RPC:       $([[ $OPEN_RPC -eq 1 ]] && echo "${RPC_PORT}/tcp from $LAN_CIDR" || echo "not opened")
  Extra ports:       ${EXTRA_RULES[*]:-none}
  Blocked hosts:     ${BLOCK_HOSTS[*]:-none}
  IPv6 outbound:     $([[ $ALLOW_IPV6_OUT -eq 1 ]] && echo "not blocked (default policy)" || echo "denied")

EOF
   if [[ -n "${SSH_CONNECTION:-}" ]]; then
      ssh_client="${SSH_CONNECTION%% *}"
      echo "Current SSH client address: $ssh_client"
      echo "Make sure it is covered by --ssh-cidr ($SSH_CIDR) before continuing."
      echo
   fi
   read -r -p "Type 'yes' to continue: " answer
   [[ "$answer" == "yes" ]] || die "Aborted; firewall was not changed."
fi

# Reset disables UFW, so rules can be rebuilt before enabling it again.
info "Resetting UFW..."
if ((DRY_RUN == 1)); then
   run_ufw --force reset
else
   run_ufw --force reset >/dev/null
fi

info "Setting default policies..."
run_ufw default deny incoming
run_ufw default allow outgoing
run_ufw default deny routed

# Explicit deny rules must be added before the wider subnet allow rules.
if ((${#BLOCK_HOSTS[@]})); then
   for host in "${BLOCK_HOSTS[@]}"; do
      run_ufw deny in from "$host" to any comment "Block host $host"
   done
fi

run_ufw deny in from ::/0 to ::/0 comment 'Deny all IPv6 inbound'
if ((ALLOW_IPV6_OUT == 0)); then
   run_ufw deny out from ::/0 to ::/0 comment 'Deny all IPv6 outbound'
fi

info "Adding LAN allow rules..."
run_ufw limit from "$SSH_CIDR" to any port "$SSH_PORT" proto tcp comment 'SSH from LAN'
run_ufw allow from "$LAN_CIDR" to any port "$P2P_PORT" proto tcp comment 'Bitcoin P2P from LAN'
if ((OPEN_RPC == 1)); then
   run_ufw allow from "$LAN_CIDR" to any port "$RPC_PORT" proto tcp comment 'Bitcoin RPC from LAN'
fi
for rule in "${EXTRA_RULES[@]}"; do
   port="${rule%/*}"
   proto="${rule#*/}"
   run_ufw allow from "$LAN_CIDR" to any port "$port" proto "$proto" comment "Extra $port/$proto from LAN"
done

if ((DRY_RUN == 1)); then
   printf '\nDry run complete; no UFW rules were changed.\n'
   exit 0
fi

info "Enabling UFW..."
run_ufw --force enable

printf '\n'
run_ufw status verbose

cat <<EOF

Firewall profile installed.

Notes:
  - SSH is rate-limited from $SSH_CIDR on ${SSH_PORT}/tcp.
  - Mainnet Bitcoin P2P ${P2P_PORT}/tcp and RPC ${RPC_PORT}/tcp are allowed only from $LAN_CIDR.
  - ${EXTRA_RULES[*]:-No extra ports were allowed.}
  - If you need the old 9090 or Electrum/Electrs rules, re-run with:
      --extra 9090/tcp --extra 50001/tcp
  - P2P/RPC rules only work if Bitcoin Core listens on the LAN. Configure it
    from the updated node setup:
      sudo ./setup-tor-bitcoin.sh --user <bitcoin-user> \\
        --lan-ip <LAN-IP> --lan-rpc $LAN_CIDR --rpc-user <rpc-user>

EOF

if ((OPEN_RPC == 1)); then
   warn "Bitcoin RPC on ${RPC_PORT}/tcp is unencrypted HTTP. Use rpcauth, restrict $LAN_CIDR to a trusted network, and consider restricting RPC to a single wallet IP."
fi
