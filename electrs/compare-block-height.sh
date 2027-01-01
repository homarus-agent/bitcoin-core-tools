#!/usr/bin/env bash
# Compare electrs and bitcoind block heights, reporting every step.
set -uo pipefail

HOST=127.0.0.1
PORT=50001

if ! exec 3<>"/dev/tcp/$HOST/$PORT"; then
    echo "Cannot connect to $HOST:$PORT" >&2
    exit 1
fi
echo "Connected to $HOST:$PORT"

# Send one request and print the raw reply.
ask() {
    printf '%s\n' "$1" >&3
    if IFS= read -r -t 60 reply <&3; then
        echo "reply: $reply"
    else
        local status=$?
        if (( status > 128 )); then
            echo "No reply within 60 seconds." >&2
        else
            echo "electrs closed the connection." >&2
        fi
        exit 1
    fi
}

ask '{"id":0,"method":"server.version","params":["check",["1.4","1.6"]]}'
ask '{"id":1,"method":"blockchain.headers.subscribe","params":[]}'
exec 3>&-

electrs_height="$(grep -o '"height": *[0-9]*' <<<"$reply" | grep -o '[0-9]*$')"

echo "electrs:  ${electrs_height:-not found in reply}"
echo "bitcoind: $(bitcoin-cli getblockcount)"
