#!/usr/bin/env bash
# Build electrs, force-including <cstdint> in all C++ files.
# Stop on errors, including a failed cargo inside the pipe.
set -euo pipefail



sudo apt update
sudo apt install -y build-essential libclang-dev git cargo
git clone https://github.com/romanz/electrs && cd electrs
#cargo run --locked --release -- --version  # build and print the latest version

# Directory holding the electrs source
#cd "$HOME/electrs"

# Show the compiler version
c++ --version

# cc-rs passes CXXFLAGS to the C++ compiler
export CXXFLAGS="-include cstdint"

# Build and keep a full log
cargo build --locked --release 2>&1 | tee build.log


# If it still fails
#
#!/usr/bin/env bash
# Print the first real errors from the build log, plus available memory.
#grep -n -m 20 -E "error:|Killed|fatal|No space" build.log

# RocksDB is memory-hungry to compile
#free -h
