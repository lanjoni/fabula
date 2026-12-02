# Fabula

A 3D game engine in Zig with a Janet scripting layer and WASM as a
first-class target.

The engine is built in short supervised agent sessions; the human writes
games on top of it and lives in the Janet netrepl. Levels are authored in
Crocotile 3D and imported — Fabula never authors levels.

## Stack

- Zig 2026.4.10-mach (mach nominated Zig 0.16.0-dev.3142, pinned in tools/)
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

## Building

```sh
scripts/check     # zig build test + ReleaseSafe native + wasm build
zig build run     # boot the engine locally
zig build run-triangle   # native renderer gate app
scripts/wasm      # wasm build to zig-out/web (needs tools/emsdk)
```

Third-party code lives vendored and pinned under `vendor/`.
