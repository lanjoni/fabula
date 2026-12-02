#!/usr/bin/env bash
set -euo pipefail
set -x

OPENGL_REV=9cb90ca4902d588bef3c830fbb1da484893bd5fb
EGL_REV=3d7796b3721d93976b6bfe536aa97bbc4bce8667
MESA_REV=d15e4274f6268c33fbddd1021779ad1cd85c1156

# `git clone --depth 1` but at a specific revision
git_clone_rev() {
    repo=$1
    rev=$2
    dir=$3

    rm -rf "$dir"
    mkdir "$dir"
    pushd "$dir"
    git init -q
    git fetch "$repo" "$rev" --depth 1
    git checkout -q FETCH_HEAD
    popd
}

rm -rf GL GLES GLES2 GLES3 GLSC2 EGL KHR

git_clone_rev https://github.com/KhronosGroup/OpenGL-Registry.git "$OPENGL_REV" _opengl
mv _opengl/api/{GL,GLES,GLES2,GLES3,GLSC2} .
rm -rf GLES/1.0 # this directory contains headers for GLES 1.0 that we can't support
rm -rf _opengl

git_clone_rev https://github.com/KhronosGroup/EGL-Registry.git "$EGL_REV" _egl
mv _egl/api/{EGL,KHR} .
rm -rf _egl

git_clone_rev https://gitlab.freedesktop.org/mesa/mesa.git "$MESA_REV" _mesa
mv _mesa/include/GL/{gl,glx}.h GL
cp _mesa/docs/license.rst GL/LICENSE-Mesa.rst
rm -rf _mesa

# Generate per-directory LICENSE files from SPDX headers in copied files.
# The Khronos repos do not include a standalone LICENSE file:
# https://github.com/KhronosGroup/OpenGL-Registry/issues/628
generate_spdx_license() {
    dir=$1
    {
        echo "The upstream repository does not include a standalone LICENSE file."
        echo "See: https://github.com/KhronosGroup/OpenGL-Registry/issues/628"
        echo ""
        echo "SPDX license identifiers extracted from each file:"
        echo ""
        find "$dir" -maxdepth 1 -type f -name '*.h' | sort | while read -r f; do
            spdx=$(grep -m1 'SPDX-License-Identifier:' "$f" || true)
            if [ -n "$spdx" ]; then
                echo "  $(basename "$f"): $(echo "$spdx" | sed 's/.*SPDX-License-Identifier: *//' | sed 's/[* ]*$//')"
            else
                copyright=$(grep -m1 'Copyright' "$f" || true)
                echo "  $(basename "$f"): (no SPDX identifier; see file header) $(echo "$copyright" | sed 's/^[* ]*//')"
            fi
        done
    } > "$dir/LICENSE"
}

for dir in GL GLES GLES2 GLES3 GLSC2 EGL KHR; do
    generate_spdx_license "$dir"
done
