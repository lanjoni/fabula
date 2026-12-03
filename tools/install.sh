#!/bin/sh
# Installs the pinned toolchain under tools/ (see tools/UPSTREAM).
# Usage: tools/install.sh [zig|emsdk]   (no arg = both)
# Skips what already exists; safe to re-run.
set -e
cd "$(dirname "$0")/.."

ZIG_URL=https://pkg.hexops.org/zig/zig-x86_64-linux-0.16.0-dev.3142+5ccfeb926.tar.xz
ZIG_DIR=zig-x86_64-linux-0.16.0-dev.3142+5ccfeb926
ZIG_SHA=ab4e7bf6358a63e50aeec2243547b63791c75523685ad458d0c339448d723a88
EMSDK_REPO=https://github.com/emscripten-core/emsdk
EMSDK_VER=7.0.1

want() { [ -z "$1" ] || [ "$1" = "$2" ]; }

case "$1" in ''|zig|emsdk) ;; *) echo "usage: tools/install.sh [zig|emsdk]" >&2; exit 2;; esac

if want "$1" zig && [ ! -x tools/zig/zig ]; then
    curl -L -o zig.tar.xz "$ZIG_URL"
    echo "$ZIG_SHA  zig.tar.xz" | sha256sum -c
    tar xf zig.tar.xz
    rm -rf tools/zig && mv "$ZIG_DIR" tools/zig
    rm zig.tar.xz
elif want "$1" zig; then
    echo "tools/zig: present"
fi

if want "$1" emsdk && [ ! -x tools/emsdk/emsdk ]; then
    git clone "$EMSDK_REPO" tools/emsdk
    (cd tools/emsdk && ./emsdk install "$EMSDK_VER" && ./emsdk activate "$EMSDK_VER")
    rm -rf tools/emsdk/.git tools/emsdk/downloads
elif want "$1" emsdk; then
    echo "tools/emsdk: present"
fi
