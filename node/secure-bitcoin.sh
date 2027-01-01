#!/usr/bin/env bash
# secure-bitcoin.sh
# Hardens ownership and permissions under the Bitcoin Core data directory:
# directories 700, regular files 600, owned by the invoking user.
#
# Symlinks themselves are left alone: their targets are NOT followed or
# modified (so a symlink inside ~/.bitcoin cannot cause chmod/chown outside it).
# Stop bitcoind before running if you want to avoid racing the node.
#
# Usage: ./secure-bitcoin.sh

set -euo pipefail

BITCOIN_DIR="${HOME}/.bitcoin"
OWNER="$(id -un):$(id -gn)"

echo "Bitcoin Core permission hardening"
echo "Directory: $BITCOIN_DIR"

if [[ ! -d "$BITCOIN_DIR" ]]; then
    echo "ERROR: Bitcoin directory not found." >&2
    exit 1
fi

# Resolve the Bitcoin root directory itself (the path may be a symlink to a data dir).
BITCOIN_DIR="$(realpath "$BITCOIN_DIR")"

# Fix ownership recursively. Symlinks are not followed.
sudo chown -R "$OWNER" "$BITCOIN_DIR"

# Secure real directories (not symlinks), 700.
find "$BITCOIN_DIR" -type d \
    -exec chmod 700 {} +

# Secure real regular files (not symlinks), 600.
find "$BITCOIN_DIR" -type f \
    -exec chmod 600 {} +

echo
echo "Permissions updated."
echo "Symlinks were skipped (targets untouched)."
echo
echo "Verification:"
find "$BITCOIN_DIR" -printf '%M %u:%g %p\n'

echo
echo "Done."
