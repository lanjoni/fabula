#!/bin/sh
# Engine checkout bootstrap: installs the pinned zig + emsdk into the
# repo's tools/ (scripts/check and scripts/wasm-compile-examples resolve it there).
#
# The pins (zig version+SHA, emsdk version) live in
# scripts/install-tools — the single source; keep toolchain bumps in
# one place.
# Usage: [zig|emsdk]   (no arg = both). Skips what exists; re-run safe.
set -e
export FABULA_TOOLS_DIR="$PWD/tools"
exec bash "$(cd "$(dirname "$0")/../scripts" && pwd)/install-tools" "$@"
