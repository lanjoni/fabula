#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Fetching latest revisions..."

OPENGL_REV=$(git ls-remote https://github.com/KhronosGroup/OpenGL-Registry.git HEAD | cut -f1)
echo "  OPENGL_REV=$OPENGL_REV"

EGL_REV=$(git ls-remote https://github.com/KhronosGroup/EGL-Registry.git HEAD | cut -f1)
echo "  EGL_REV=$EGL_REV"

MESA_REV=$(git ls-remote https://gitlab.freedesktop.org/mesa/mesa.git HEAD | cut -f1)
echo "  MESA_REV=$MESA_REV"

sed -i.bak \
    -e "s|^OPENGL_REV=.*|OPENGL_REV=$OPENGL_REV|" \
    -e "s|^EGL_REV=.*|EGL_REV=$EGL_REV|" \
    -e "s|^MESA_REV=.*|MESA_REV=$MESA_REV|" \
    generate.sh && rm -f generate.sh.bak

echo "Updated generate.sh. Run ./generate.sh to regenerate."
