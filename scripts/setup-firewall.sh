#!/usr/bin/env bash
# setup-firewall.sh
# Optional UFW helper for a Bitcoin node on a home/LAN machine.
#
# WARNING: with RESET_UFW=1 this runs `ufw --force reset`, which DELETES all
# existing UFW rules. Review the variables and the script before running.
#
# Usage:
#   sudo RESET_UFW=1 LAN=192.168.1.0/24 ./setup-firewall.sh
#
# Configuration (environment variables):
#   RESET_UFW=1            Required to wipe and recreate rules from scratch.
#   LAN=192.168.1.0/24     LAN subnet allowed to reach the P2P port.
#   P2P_PORTS="8333"       Space-separated P2P ports to allow from LAN
#                          (mainnet 8333, testnet4 48333, signet 38333,
#                           regtest 18444).
#   RPC_PORTS=""           Space-separated RPC ports to allow from LAN.
#                          Empty by default: keep RPC on localhost and use an
#                          SSH tunnel instead.
#   LXD_IF=""              Set to e.g. lxdbr0 to allow traffic on an LXD bridge.
#   BLOCK_ROUTER=""        Router IP to block completely (optional).
#   BLOCK_IPV6=0           Set to 1 to deny all IPv6 in/out (optional).

set -euo pipefail

RESET_UFW="${RESET_UFW:-0}"
LAN="${LAN:-192.168.1.0/24}"
P2P_PORTS="${P2P_PORTS:-8333}"
RPC_PORTS="${RPC_PORTS:-}"
LXD_IF="${LXD_IF:-}"
BLOCK_ROUTER="${BLOCK_ROUTER:-}"
BLOCK_IPV6="${BLOCK_IPV6:-0}"

# Must run as root.
[[ $EUID -eq 0 ]] || { echo "Please run with sudo." >&2; exit 1; }

if [[ "$RESET_UFW" != "1" ]]; then
    cat >&2 <<'EOF'
This script rewrites UFW rules. Re-run with RESET_UFW=1 to confirm that your
existing UFW rules may be deleted (ufw --force reset), for example:

  sudo RESET_UFW=1 LAN=192.168.1.0/24 ./setup-firewall.sh

See the variable list at the top of this script for P2P_PORTS, RPC_PORTS,
LXD_IF, BLOCK_ROUTER, and BLOCK_IPV6.
EOF
    exit 1
fi

# Install UFW if it is missing.
if ! command -v ufw >/dev/null; then
    apt-get update
    apt-get install -y ufw
fi

# Start from a clean state (UFW backs up the old rule files).
ufw --force reset

# Default policies.
ufw default deny incoming
ufw default allow outgoing
ufw default deny routed

# Optional: block the router on all ports (added first so it is checked first).
if [[ -n "$BLOCK_ROUTER" ]]; then
    ufw deny from "$BLOCK_ROUTER"
fi

# Optional: allow traffic on an LXD bridge (IPv4 only).
if [[ -n "$LXD_IF" ]]; then
    ufw route allow out on "$LXD_IF" from 0.0.0.0/0
    ufw route allow in on "$LXD_IF" from 0.0.0.0/0
    ufw allow in on "$LXD_IF" from 0.0.0.0/0
fi

# Optional: block IPv6 traffic in and out.
if [[ "$BLOCK_IPV6" == "1" ]]; then
    ufw deny in from ::/0
    ufw deny out to ::/0
fi

# Bitcoin P2P ports, LAN only.
for port in $P2P_PORTS; do
    ufw allow from "$LAN" to any port "$port" proto tcp
done

# Bitcoin RPC ports, LAN only (empty by default; prefer localhost + SSH tunnel).
for port in $RPC_PORTS; do
    ufw allow from "$LAN" to any port "$port" proto tcp
done

# Turn the firewall on (also enables it at boot).
ufw --force enable

# Show the result.
ufw status numbered
ufw status verbose
