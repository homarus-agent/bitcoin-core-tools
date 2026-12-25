#!/usr/bin/env bash
# install-bitcoin.sh
# Uncompresses a Bitcoin Core release tarball and installs it into /usr/local.
#
# This script does NOT verify checksums or signatures. Download the release,
# SHA256SUMS, and signatures from https://bitcoincore.org/en/download/ and
# verify them first (see the documentation on that page).
#
# Usage:
#   chmod +x install-bitcoin.sh
#   ./install-bitcoin.sh bitcoin-32.1-x86_64-linux-gnu.tar.gz

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <bitcoin-*.tar.gz>" >&2
    exit 1
fi

ARCHIVE="$1"

if [[ ! -f "$ARCHIVE" ]]; then
    echo "Error: archive '$ARCHIVE' not found in $(pwd)" >&2
    exit 1
fi

# Detect the top-level directory inside the tarball instead of assuming a name.
# sed reads the whole stream (no SIGPIPE under pipefail) and prints only line 1.
SRC="$(tar -tzf "$ARCHIVE" | cut -d/ -f1 | sed -n '1p')"
if [[ -z "$SRC" || "$SRC" == "." || "$SRC" == */* || "$SRC" == ".." ]]; then
    echo "Error: could not determine the top-level directory in '$ARCHIVE'" >&2
    exit 1
fi

# Uncompress the archive into the current directory.
echo "Extracting '$ARCHIVE' ..."
tar -xzf "$ARCHIVE"

if [[ ! -d "$SRC/bin" ]]; then
    echo "Error: $SRC/bin not found after extracting '$ARCHIVE'" >&2
    exit 1
fi

# Install executables into /usr/local/bin.
sudo install -m 0755 -o root -g root -t /usr/local/bin "$SRC"/bin/*

# Install libexec helpers too, if this release ships them.
if [[ -d "$SRC/libexec" ]]; then
    sudo install -d -m 0755 /usr/local/libexec
    sudo install -m 0755 -o root -g root -t /usr/local/libexec "$SRC"/libexec/*
fi

# Confirm it works.
bitcoind --version | head -n 1
