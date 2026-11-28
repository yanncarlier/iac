#!/usr/bin/env bash
#
# setup-brave-confs.sh
#
# Create a per-instance config file with BRAVE_INNER_SANDBOX=0 for each
# instance name given (or the five defaults). Existing config files are
# never overwritten.
#
# Usage:
#   chmod +x setup-brave-confs.sh
#   ./setup-brave-confs.sh                  # work personal banking shopping testing
#   ./setup-brave-confs.sh alpha beta       # custom names

set -euo pipefail

BASE_DIR="${BRAVE_INSTANCES_DIR:-$HOME/brave-instances}"

if [ "$#" -gt 0 ]; then
    INSTANCES=("$@")
else
    INSTANCES=(work personal banking shopping testing)
fi

mkdir -p "$BASE_DIR"

for name in "${INSTANCES[@]}"; do
    if ! [[ "$name" =~ ^[A-Za-z0-9_-]+$ ]]; then
        echo "Skipping invalid name: $name" >&2
        continue
    fi

    conf="$BASE_DIR/$name.conf"

    if [ -e "$conf" ]; then
        echo "Exists, not touching: $conf"
        echo "  (make sure it contains BRAVE_INNER_SANDBOX=0)"
        continue
    fi

    cat > "$conf" <<'EOF'
# Brave's SUID sandbox cannot work inside bwrap, so bwrap is the sandbox.
BRAVE_INNER_SANDBOX=0
EOF
    echo "Created: $conf"
done