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

# Instances below are detached: they outlive this script, so they must not be
# tied to its lifetime via --die-with-parent (which brave-bwrap.sh honours via
# BRAVE_DIE_WITH_PARENT). Otherwise every browser would be killed the moment
# this script exits after the loop.
export BRAVE_DIE_WITH_PARENT=0

for name in "${INSTANCES[@]}"; do
    echo "Launching: $name"
    # setsid puts each instance in its own session so closing this terminal
    # won't kill it. It does NOT change the parent process: this script stays
    # the parent of each bwrap until it exits, which is why the instances
    # must not use --die-with-parent.
    setsid "$LAUNCHER" "$name" >/dev/null 2>&1 &
    sleep 1
done

echo "Started ${#INSTANCES[@]} instances."