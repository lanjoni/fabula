#!/bin/sh
# Toolchain installer: pins live at the top. Toolchain upgrades edit
# the pins here (and the CI emsdk cache key, if bumped).
# Usage: tools/install.sh [zig|emsdk]   (no arg = both)
# Skips what already exists; safe to re-run.
set -e
cd "$(dirname "$0")/.."

ZIG_URL=https://ziglang.org/download/0.16.0/zig-x86_64-linux-0.16.0.tar.xz
ZIG_DIR=zig-x86_64-linux-0.16.0
ZIG_SHA=70e49664a74374b48b51e6f3fdfbf437f6395d42509050588bd49abe52ba3d00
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
