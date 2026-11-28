#!/usr/bin/env bash
#
# launch-brave-all.sh
#
# Start several isolated Brave instances at once.
#
# Usage:
#   ./launch-brave-all.sh                      # starts the default five
#   ./launch-brave-all.sh alpha beta gamma     # starts the names you give

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAUNCHER="$SCRIPT_DIR/brave-bwrap.sh"

if [ ! -x "$LAUNCHER" ]; then
    echo "Error: $LAUNCHER not found or not executable." >&2
    exit 1
fi

if [ "$#" -gt 0 ]; then
    INSTANCES=("$@")
else
    INSTANCES=(work personal banking shopping testing)
fi

for name in "${INSTANCES[@]}"; do
    echo "Launching: $name"
    # setsid detaches each instance so closing this terminal won't kill it
    setsid "$LAUNCHER" "$name" >/dev/null 2>&1 &
    sleep 1
done

echo "Started ${#INSTANCES[@]} instances."