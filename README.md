# Fabula

A 3D game engine in Zig with a Janet scripting layer and WASM as a
first-class target.

The engine is built in short supervised agent sessions; the human writes
games on top of it and lives in the Janet netrepl. Levels are authored in
Crocotile 3D and imported — Fabula never authors levels.

## Stack

- Zig 0.16.0-dev.3142 (mach-nominated nightly, pinned in tools/)
- raylib 6.2 renderer (OpenGL 3.3 native, WebGL2 on web via Emscripten)
- Jolt physics (single-threaded), Recast/Detour navigation, via vendored shims
- Janet 1.43.1 embedded (amalgamated, vendored)

Renderer history: Phase 0 spiked Mach (native triangle passed) but its
webgpu/wasm path does not exist in current upstream, so the pre-authorized
pivot to raylib + Emscripten happened before any game-facing code. Game code
must stay behind the engine's renderer seam so a future swap stays cheap.

WASM is not retrofitted: every session ends with native build, wasm build,
and tests green (zig objects for wasm32-freestanding + emsdk link — scripts/wasm).

## Docs (project memory)

1. `docs/architecture.md` — stack, principles, platform policy
2. `docs/protocol.md` — the Janet-facing API contract
3. `docs/scripting.md` — conventions for Janet game scripts
4. `docs/roadmap.md` — current phase and acceptance gates
5. `docs/journal.md` — decision log; latest entries are current truth

Read these before doing anything. `docs/protocol.md` is human-maintained;
engine code implements it and never extends it without sign-off.

## Setup (first run after clone)

Binaries are not committed. Install the two tools under `tools/` before
the first build. Versions and checksums live in `tools/UPSTREAM`.

```sh
# 1. Pinned build compiler (must be tools/zig — do NOT use the system
#    zig; only this nightly compiles the vendored build scripts)
curl -L -o zig.tar.xz https://pkg.hexops.org/zig/zig-x86_64-linux-0.16.0-dev.3142+5ccfeb926.tar.xz
echo "ab4e7bf6358a63e50aeec2243547b63791c75523685ad458d0c339448d723a88  zig.tar.xz" | sha256sum -c
tar xf zig.tar.xz && mv zig-x86_64-linux-0.16.0-dev.3142+5ccfeb926 tools/zig && rm zig.tar.xz

# 2. Emscripten for the wasm build (activate runs once per install)
git clone https://github.com/emscripten-core/emsdk tools/emsdk
cd tools/emsdk && ./emsdk install 7.0.1 && ./emsdk activate 7.0.1 && cd ../..

# 3. Verify: tests + native build + wasm build, all green
scripts/check
```

Native examples need the usual X11/GL dev packages (libgl, libx11). The
system zig will not work: only the pinned nightly compiles the vendored
build scripts. Toolchain upgrades are their own sessions (tools/UPSTREAM).

## Building and running

Always build with the pinned compiler: `tools/zig/zig` (or `scripts/`).

```sh
scripts/check             # all gates: zig build test + ReleaseSafe native + wasm

tools/zig/zig build               # native build into zig-out/bin
tools/zig/zig build run           # boot the engine locally
tools/zig/zig build run-triangle  # native renderer gate app
tools/zig/zig build run-gltf-view # the Crocotile glTF fixture viewer

scripts/wasm              # wasm build into zig-out/web (needs tools/emsdk)
```

To view a web bundle, serve `zig-out/web` over http and open the html
(the browser needs a server; `file://` does not work, and browsers cache
the .js/.wasm aggressively — hard refresh after a rebuild):

```sh
cd zig-out/web && python3 -m http.server 8000
# then open http://127.0.0.1:8000/fabula-gltf-view.html
```

Third-party code lives vendored and pinned under `vendor/`.
