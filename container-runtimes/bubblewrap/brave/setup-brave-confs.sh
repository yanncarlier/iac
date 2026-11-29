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
        echo ""
        continue
    fi

    cat > "$conf" <<'EOF'
# Optional per-instance config file (sourced by this script, lives OUTSIDE
# the sandbox so the browser cannot modify it):
#   ~/brave-instances/NAME.conf
# Variables you can set there or in your environment:
#   BRAVE_DISPLAY=auto|wayland|x11   (default: auto)
#   BRAVE_GPU=1|0                    (default: 1, 0 = disable GPU access)
#   BRAVE_AUDIO=1|0                  (default: 1, 0 = no sound)
#   BRAVE_INNER_SANDBOX=1|0          (default: 1; set 0 only if Brave fails
#                                     to start because its own sandbox cannot
#                                     nest inside bwrap)
#   BRAVE_PROXY="socks5://host:port" (default: none)
#   BRAVE_EXTRA_FLAGS="--flag1 --flag2"
#   BRAVE_BIN=/path/to/brave-browser (default: auto-detect)

# Brave's SUID sandbox cannot work inside bwrap, so bwrap is the sandbox.
BRAVE_INNER_SANDBOX=0
BRAVE_EXTRA_FLAGS="--test-type"
#BRAVE_EXTRA_FLAGS="--no-sandbox"

EOF
    echo "Created: $conf"
done