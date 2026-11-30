#!/usr/bin/env bash
#
# brave-bwrap.sh
#
# Run a Brave browser instance inside a Bubblewrap (bwrap) sandbox.
# Every instance NAME gets:
#   - its own private home directory:  ~/brave-instances/NAME/
#   - its own /tmp, /run, process namespace, hostname and machine-id
#   - NO access to your real home directory, other instances, or the host
#     D-Bus session bus
#
# Usage:
#   ./brave-bwrap.sh NAME [-- extra brave args...]
#   ./brave-bwrap.sh --list
#   ./brave-bwrap.sh --delete NAME
#   ./brave-bwrap.sh --help
#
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
#   BRAVE_WINDOW_SIZE="WIDTH,HEIGHT" (default: "1366,1440", the same uniform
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

set -euo pipefail

BASE_DIR="${BRAVE_INSTANCES_DIR:-$HOME/brave-instances}"
SANDBOX_HOME="/home/brave"

die() {
    echo "Error: $*" >&2
    exit 1
}

usage() {
    # Print the whole comment header after the shebang.
    awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$0"
    exit "${1:-0}"
}

list_instances() {
    if [ -d "$BASE_DIR" ]; then
        find "$BASE_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort
    fi
}

validate_name() {
    [[ "$1" =~ ^[A-Za-z0-9_-]+$ ]] \
        || die "instance name may only contain letters, digits, '_' and '-'."
}

# ---------------------------------------------------------------- arguments
[ "$#" -ge 1 ] || usage 1

case "$1" in
    -h|--help)
        usage 0
        ;;
    --list)
        list_instances
        exit 0
        ;;
    --delete)
        [ "$#" -eq 2 ] || die "usage: $0 --delete NAME"
        validate_name "$2"
        target="$BASE_DIR/$2"
        [ -d "$target" ] || die "no such instance: $2"
        read -r -p "Permanently delete '$target' and all its data? [y/N] " answer
        if [[ "$answer" =~ ^[Yy]$ ]]; then
            rm -rf -- "$target"
            echo "Deleted $target"
        else
            echo "Cancelled."
        fi
        exit 0
        ;;
esac

NAME="$1"
shift
validate_name "$NAME"

# Allow an optional "--" separator before extra Brave arguments
if [ "${1:-}" = "--" ]; then
    shift
fi

# ------------------------------------------------------------- dependencies
command -v bwrap >/dev/null 2>&1 \
    || die "bubblewrap is not installed. Run: sudo apt install bubblewrap"

# ------------------------------------------------------------ configuration
INSTANCE_DIR="$BASE_DIR/$NAME"
CONF_FILE="$BASE_DIR/$NAME.conf"

# Defaults (environment variables override these)
: "${BRAVE_DISPLAY:=auto}"
: "${BRAVE_GPU:=1}"
: "${BRAVE_AUDIO:=1}"
: "${BRAVE_INNER_SANDBOX:=1}"
: "${BRAVE_PROXY:=}"
: "${BRAVE_EXTRA_FLAGS:=}"
: "${BRAVE_WINDOW_SIZE:=1366,1440}"
: "${BRAVE_WINDOW_POSITION:=}"
: "${BRAVE_BIN:=}"
: "${BRAVE_LOG:=off}"
: "${BRAVE_DETACH:=1}"
: "${BRAVE_DIE_WITH_PARENT:=0}"

mkdir -p "$BASE_DIR"
mkdir -p -m 700 "$INSTANCE_DIR"

# Per-instance config overrides everything above
if [ -f "$CONF_FILE" ]; then
    # shellcheck disable=SC1090
    source "$CONF_FILE"
fi

# ------------------------------------------------------------ find Brave
if [ -n "$BRAVE_BIN" ]; then
    LAUNCHER="$BRAVE_BIN"
elif [ -x /opt/brave.com/brave/brave-browser ]; then
    LAUNCHER="/opt/brave.com/brave/brave-browser"
else
    LAUNCHER="$(command -v brave-browser || command -v brave || true)"
fi

[ -n "$LAUNCHER" ] || die "Brave not found. Install it from Brave's apt repository (brave.com/linux)."

LAUNCHER_REAL="$(readlink -f "$LAUNCHER")"

case "$LAUNCHER_REAL" in
    /snap/*)
        die "Brave is installed as a snap, which does not work with bwrap. Install the .deb from Brave's apt repository."
        ;;
    /usr/*|/opt/brave.com/*)
        ;;
    *)
        die "Brave is at '$LAUNCHER_REAL'. Only /usr and /opt/brave.com are mounted in the sandbox. Install Brave from the apt repository or edit this script."
        ;;
esac

# ------------------------------------------------------------ host details
HOST_UID="$(id -u)"
HOST_GID="$(id -g)"
HOST_RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$HOST_UID}"
SB_RUNTIME="/run/user/$HOST_UID"

# Fake identity files so the sandbox does not see your real username or
# the host machine-id. The machine-id is stable per instance name.
PASSWD_DATA="brave:x:${HOST_UID}:${HOST_GID}:brave:${SANDBOX_HOME}:/bin/false"
GROUP_DATA="brave:x:${HOST_GID}:"
MACHINE_ID_DATA="$(printf 'brave-instance-%s' "$NAME" | md5sum | cut -c1-32)"

# ------------------------------------------------------------ display mode
USE_WAYLAND=0
USE_X11=0

case "$BRAVE_DISPLAY" in
    wayland) USE_WAYLAND=1 ;;
    x11)     USE_X11=1 ;;
    auto)
        if [ -n "${WAYLAND_DISPLAY:-}" ]; then
            USE_WAYLAND=1
        elif [ -n "${DISPLAY:-}" ]; then
            USE_X11=1
        fi
        ;;
    *) die "BRAVE_DISPLAY must be auto, wayland or x11." ;;
esac

[ "$USE_WAYLAND" -eq 1 ] || [ "$USE_X11" -eq 1 ] \
    || die "No display found (WAYLAND_DISPLAY / DISPLAY are both unset)."

# ------------------------------------------------------------ bwrap args
BWRAP_ARGS=(
    # Namespaces: user, pid, ipc, uts, cgroup, net. Network is re-shared below.
    --unshare-all
    --share-net
    --new-session
    --hostname "brave-$NAME"

    # Read-only system
    --ro-bind /usr /usr
    --symlink usr/bin /bin
    --symlink usr/sbin /sbin
    --symlink usr/lib /lib
    --ro-bind-try /opt/brave.com /opt/brave.com

    # Virtual filesystems
    --proc /proc
    --dev /dev
    --tmpfs /tmp
    --tmpfs /var/tmp
    --perms 0700 --dir "$SB_RUNTIME"

    # Private home: the ONLY writable persistent location
    --bind "$INSTANCE_DIR" "$SANDBOX_HOME"
    --chdir "$SANDBOX_HOME"

    # Fake identity files
    --ro-bind-data 3 /etc/passwd
    --ro-bind-data 4 /etc/group
    --ro-bind-data 5 /etc/machine-id
)

# lib64 only exists on some architectures (e.g. amd64)
if [ -e /lib64 ]; then
    BWRAP_ARGS+=(--symlink usr/lib64 /lib64)
fi

# --die-with-parent kills the sandbox when the process that launched bwrap
# exits. Detached launches (the default) exit right after starting the
# browser, so the two options cannot be combined.
if [ "$BRAVE_DIE_WITH_PARENT" = "1" ]; then
    if [ "$BRAVE_DETACH" = "1" ]; then
        die "BRAVE_DIE_WITH_PARENT=1 conflicts with BRAVE_DETACH=1 (the default); use BRAVE_DETACH=0."
    fi
    BWRAP_ARGS+=(--die-with-parent)
fi

# Selected, read-only pieces of /etc (networking, TLS, fonts, time, loader)
for etc_item in \
    resolv.conf hosts nsswitch.conf host.conf \
    ssl ca-certificates \
    fonts localtime timezone \
    ld.so.cache ld.so.conf ld.so.conf.d \
    alternatives mime.types
do
    BWRAP_ARGS+=(--ro-bind-try "/etc/$etc_item" "/etc/$etc_item")
done

# Environment: start clean, then add only what Brave needs
BWRAP_ARGS+=(
    --clearenv
    --setenv HOME "$SANDBOX_HOME"
    --setenv USER brave
    --setenv LOGNAME brave
    --setenv PATH "/usr/local/bin:/usr/bin:/bin"
    --setenv LANG "${LANG:-C.UTF-8}"
    --setenv XDG_RUNTIME_DIR "$SB_RUNTIME"
    --setenv TMPDIR /tmp
)

# Display server
BRAVE_OZONE="x11"
if [ "$USE_WAYLAND" -eq 1 ]; then
    [ -n "${WAYLAND_DISPLAY:-}" ] || die "WAYLAND_DISPLAY is not set."
    case "$WAYLAND_DISPLAY" in
        /*) WL_SOCK="$WAYLAND_DISPLAY" ;;
        *)  WL_SOCK="$HOST_RUNTIME/$WAYLAND_DISPLAY" ;;
    esac
    [ -S "$WL_SOCK" ] || die "Wayland socket not found: $WL_SOCK"
    WL_NAME="$(basename "$WL_SOCK")"
    BWRAP_ARGS+=(
        --bind "$WL_SOCK" "$SB_RUNTIME/$WL_NAME"
        --setenv WAYLAND_DISPLAY "$WL_NAME"
        --setenv XDG_SESSION_TYPE wayland
    )
    BRAVE_OZONE="wayland"
else
    # NOTE: X11 offers weak isolation. Any X11 client can observe input
    # and windows of other X11 clients. Prefer Wayland when possible.
    [ -n "${DISPLAY:-}" ] || die "DISPLAY is not set."
    BWRAP_ARGS+=(
        --ro-bind-try /tmp/.X11-unix /tmp/.X11-unix
        --setenv DISPLAY "$DISPLAY"
        --setenv XDG_SESSION_TYPE x11
    )
    XAUTH_FILE="${XAUTHORITY:-$HOME/.Xauthority}"
    if [ -f "$XAUTH_FILE" ]; then
        BWRAP_ARGS+=(
            --ro-bind "$XAUTH_FILE" /tmp/.Xauthority
            --setenv XAUTHORITY /tmp/.Xauthority
        )
    fi
fi

# GPU acceleration
BRAVE_GPU_FLAGS=()
if [ "$BRAVE_GPU" = "1" ]; then
    BWRAP_ARGS+=(
        --dev-bind-try /dev/dri /dev/dri
        --ro-bind-try /sys /sys
    )
else
    BRAVE_GPU_FLAGS+=(--disable-gpu)
fi

# Audio (PipeWire / PulseAudio sockets only)
if [ "$BRAVE_AUDIO" = "1" ]; then
    if [ -S "$HOST_RUNTIME/pipewire-0" ]; then
        BWRAP_ARGS+=(--bind "$HOST_RUNTIME/pipewire-0" "$SB_RUNTIME/pipewire-0")
    fi
    if [ -S "$HOST_RUNTIME/pulse/native" ]; then
        BWRAP_ARGS+=(
            --bind "$HOST_RUNTIME/pulse/native" "$SB_RUNTIME/pulse/native"
            --setenv PULSE_SERVER "unix:$SB_RUNTIME/pulse/native"
        )
    fi
fi

# ------------------------------------------------------------ Brave flags
BRAVE_FLAGS=(
    "--user-data-dir=$SANDBOX_HOME/profile"
    "--class=brave-$NAME"
    "--ozone-platform=$BRAVE_OZONE"
    --no-first-run
    --no-default-browser-check
    --password-store=basic
)

BRAVE_FLAGS+=("${BRAVE_GPU_FLAGS[@]}")

if [ "$BRAVE_INNER_SANDBOX" = "0" ]; then
    # Brave's own sandbox is disabled; bwrap is then the only sandbox layer.
    BRAVE_FLAGS+=(--no-sandbox)
fi

if [ -n "$BRAVE_PROXY" ]; then
    BRAVE_FLAGS+=("--proxy-server=$BRAVE_PROXY")
fi

if [ -n "$BRAVE_WINDOW_SIZE" ]; then
    BRAVE_FLAGS+=("--window-size=$BRAVE_WINDOW_SIZE")
fi

if [ -n "$BRAVE_WINDOW_POSITION" ]; then
    BRAVE_FLAGS+=("--window-position=$BRAVE_WINDOW_POSITION")
fi

if [ -n "$BRAVE_EXTRA_FLAGS" ]; then
    read -r -a EXTRA_FLAGS_ARRAY <<< "$BRAVE_EXTRA_FLAGS"
    BRAVE_FLAGS+=("${EXTRA_FLAGS_ARRAY[@]}")
fi

# ------------------------------------------------------------ launch
# Where browser output (stdout + stderr) goes. Chromium/Brave is chatty:
# every D-Bus probe it cannot satisfy inside the sandbox (the host bus is
# deliberately not passed in) prints an ERROR line, and that is harmless.
# Default is /dev/null, like brave-launch-all.sh. Use BRAVE_LOG=terminal to
# see the output (foreground only), or BRAVE_LOG=name.log to keep it for
# debugging.
LOG_TARGET=""
case "$BRAVE_LOG" in
    off|none|auto)  LOG_TARGET="/dev/null" ;;
    terminal)       LOG_TARGET="" ;;
    /*)             LOG_TARGET="$BRAVE_LOG" ;;
    *)              LOG_TARGET="$BASE_DIR/$BRAVE_LOG" ;;
esac

echo "Starting Brave instance '$NAME'"
echo "  Data directory : $INSTANCE_DIR"
echo "  Display backend: $BRAVE_OZONE"

if [ "$BRAVE_DETACH" = "1" ]; then
    # Detached, like brave-launch-all.sh: setsid gives the instance its own
    # session (closing this terminal won't kill it) and backgrounding returns
    # the prompt at once. A detached browser has no terminal, so "terminal"
    # logging falls back to /dev/null.
    if [ -z "$LOG_TARGET" ]; then
        echo "Note: BRAVE_LOG=terminal needs BRAVE_DETACH=0; logging to /dev/null."
        LOG_TARGET="/dev/null"
    fi
    if [ "$LOG_TARGET" != "/dev/null" ]; then
        echo "  Log file       : $LOG_TARGET"
        # Truncate on each launch so the log always matches the current run.
        : > "$LOG_TARGET"
    fi
    setsid bwrap "${BWRAP_ARGS[@]}" \
        "$LAUNCHER_REAL" "${BRAVE_FLAGS[@]}" "$@" \
        </dev/null >>"$LOG_TARGET" 2>&1 \
        3<<<"$PASSWD_DATA" 4<<<"$GROUP_DATA" 5<<<"$MACHINE_ID_DATA" &
    echo "  PID            : $!"
    exit 0
fi

# Foreground: replace this shell with bwrap and wait for the browser to exit.
if [ "$LOG_TARGET" != "/dev/null" ]; then
    echo "  Log file       : $LOG_TARGET"
    # Truncate on each launch so the log always matches the current run.
    : > "$LOG_TARGET"
fi
if [ -n "$LOG_TARGET" ]; then
    exec bwrap "${BWRAP_ARGS[@]}" \
        "$LAUNCHER_REAL" "${BRAVE_FLAGS[@]}" "$@" \
        >> "$LOG_TARGET" 2>&1 \
        3<<<"$PASSWD_DATA" 4<<<"$GROUP_DATA" 5<<<"$MACHINE_ID_DATA"
else
    exec bwrap "${BWRAP_ARGS[@]}" \
        "$LAUNCHER_REAL" "${BRAVE_FLAGS[@]}" "$@" \
        3<<<"$PASSWD_DATA" 4<<<"$GROUP_DATA" 5<<<"$MACHINE_ID_DATA"
fi