#!/usr/bin/env bash
#
# brave-setup-confs.sh
#
# Create a per-instance config file with BRAVE_INNER_SANDBOX=0 for each
# instance name given (or the five defaults). Existing config files are
# never overwritten.
#
# Usage:
#   chmod +x brave-setup-confs.sh
#   ./brave-setup-confs.sh                  # work personal banking shopping testing
#   ./brave-setup-confs.sh alpha beta       # custom names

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
#   BRAVE_WINDOW_SIZE="WIDTH,HEIGHT" (default: "1366,1440, the same uniform
#                                     size brave-launch-all.sh uses; set it
#                                     empty in a NAME.conf to make Brave
#                                     remember each window's last size again)
#   BRAVE_WINDOW_POSITION="X,Y"     (default: none; honoured on X11, most
#                                     Wayland compositors ignore positioning)
#   BRAVE_BIN=/path/to/brave-browser (default: auto-detect)
#   BRAVE_LOG=off|terminal|/path.log (default: off = discard browser output
#                                     like brave-launch-all.sh; "terminal" =
#                                     show it (needs BRAVE_DETACH=0); a path =
#                                     log to that file)
#   BRAVE_DETACH=1|0                (default: 1 = start the browser detached,
#                                     like brave-launch-all.sh: the prompt
#                                     comes back at once and closing the
#                                     terminal does not kill the browser.
#                                     0 = run in the foreground and wait
#                                     until the browser exits)
#   BRAVE_DIE_WITH_PARENT=1|0        (default: 0; 1 = tie the sandbox to the
#                                     launching process, killing it when that
#                                     process exits. Incompatible with
#                                     BRAVE_DETACH=1 (the default): the script
#                                     exits right after starting the browser,
#                                     so it would be killed immediately.)

# Brave's SUID sandbox cannot work inside bwrap, so bwrap is the sandbox.
BRAVE_INNER_SANDBOX=0
BRAVE_EXTRA_FLAGS="--test-type"
#BRAVE_EXTRA_FLAGS="--no-sandbox"

EOF
    echo "Created: $conf"
done