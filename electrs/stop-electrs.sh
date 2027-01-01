#!/usr/bin/env bash
# Ask electrs to stop (same signal as Ctrl+C).
if pkill -INT -x electrs; then
    echo "Stop signal sent"
else
    echo "electrs is not running"
fi
