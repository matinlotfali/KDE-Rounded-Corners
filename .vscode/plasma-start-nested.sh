#!/bin/bash

set -e

# These options can be combined:
#   --cpu          draws on the CPU, as a VM without GPU acceleration does. It needs KWin 6.8 or newer.
#   --release      builds with optimizations and without debug logs.
#   --scale <n>    sets the scale of the nested screen, such as 1.25.
#   --keep-config  keeps the effect settings of the previous session.
#   --timings      saves the render time of every frame to a CSV file.
BUILD_OPTIONS=(-DCMAKE_BUILD_TYPE=Debug -DDEBUG_MAXIMIZED=1)
KWIN_OPTIONS=()
KEEP_CONFIG=false
TIMINGS=""
while [ $# -gt 0 ]; do
    case "$1" in
        # This variable lists the GPUs that KWin may use, so an empty list leaves only the CPU.
        --cpu) export KWIN_RENDER_NODES= ;;
        # Either debug option turns a Release build into a Debug build, so both are off here.
        --release) BUILD_OPTIONS=(-DCMAKE_BUILD_TYPE=Release -DDEBUG_MAXIMIZED=0 -DDEBUG_INCLUSIONS=0) ;;
        # A nested Wayland window takes its scale from the desktop, so a scale of its own needs an X11 window.
        # KWin starts that window at scale 1, so kscreen-doctor sets the scale from inside the session.
        --scale)
            KWIN_OPTIONS+=(--x11-display "${DISPLAY:?--scale needs Xwayland on the desktop}")
            KWIN_OPTIONS+=(--scale "${2:?--scale needs a number, such as 1.25}" "kscreen-doctor output.X11-0.scale.$2")
            shift ;;
        --keep-config) KEEP_CONFIG=true ;;
        --timings) TIMINGS="/tmp/krc-nested/timings" ;;
        *) echo "Usage: $0 [--cpu] [--release] [--scale <n>] [--keep-config] [--timings]" >&2; exit 1 ;;
    esac
    shift
done

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$REPO/build"
STAGE="/tmp/krc-nested/stage"
CFG="/tmp/krc-nested/config"

# Build the effect (configure first if the build dir is fresh)
cmake -S "$REPO" -B "$BUILD" "${BUILD_OPTIONS[@]}"
cmake --build "$BUILD" -j"$(nproc)"

# Stage-install into a throwaway prefix so the nested session loads THIS build instead
# of the system-installed copy. Both lookups are overridden below: the plugin .so via
# QT_PLUGIN_PATH and the .frag shader via XDG_DATA_DIRS (it is loaded by path, not bundled).
rm -rf "$STAGE"
DESTDIR="$STAGE" cmake --install "$BUILD"

# Isolated kwinrc so the host Plasma config is untouched: enable the effect and turn
# squircles on with a visible radius. Adjust here or via System Settings inside the session.
mkdir -p "$CFG"
if [ "$KEEP_CONFIG" = false ] || [ ! -f "$CFG/kwinrc" ]; then
    cat > "$CFG/kwinrc" <<'EOF'
[Plugins]
shapecornersEnabled=true

[Round-Corners]

EOF
fi

# KWin writes the frame times into the folder it starts in.
if [ -n "$TIMINGS" ]; then
    mkdir -p "$TIMINGS"
    cd "$TIMINGS"
    export KWIN_LOG_PERFORMANCE_DATA=1
    echo "Frame times go to $TIMINGS"
fi

# Launch a nested kwin_wayland running the full Plasma shell, composited by this build.
# Two isolations are required:
#   --socket          gives the nested compositor its OWN Wayland socket; without it the
#                     default (wayland-0) collides with the host session and clients can't
#                     connect, leaving a black window.
#   dbus-run-session  gives the session its OWN D-Bus bus; otherwise the host's plasmashell
#                     already owns org.kde.plasmashell and the nested shell renders black.
QT_PLUGIN_PATH="$STAGE/usr/lib/qt6/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}" \
XDG_DATA_DIRS="$STAGE/usr/share:$XDG_DATA_DIRS" \
XDG_CONFIG_HOME="$CFG" \
    dbus-run-session -- kwin_wayland --socket wayland-krc --width 1600 --height 1000 \
                        --no-lockscreen --no-global-shortcuts "${KWIN_OPTIONS[@]}" plasmashell || true
