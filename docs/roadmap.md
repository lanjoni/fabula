# Fabula — Roadmap

Method: short supervised agent sessions. One milestone per session. A session
ends with native build + wasm build + tests green, and `journal.md` updated.
Failed sessions are reverted, not debugged forward.

## Phase 0 — Skeleton (2–4 sessions)

Status: in progress — session 1 (2026-12-02) done: Janet 1.43.1 vendored
and booting, native build + tests green (`scripts/check`). Open:
Mach + zjolt + zrecast vendoring, emsdk/zig-cc wasm wiring, wasm gate.

Acceptance gates:

- [ ] `build.zig` compiles Mach, zjolt (vendored Jolt), zrecast (vendored
      Recast/Detour), Janet amalgamated — all pinned, all committed
- [ ] emsdk + `zig cc` wasm target wired; one wasm build script or flag
- [ ] CI or local script: `zig build test` + native build + wasm build
      (local script exists; wasm build not covered yet)
- [ ] WASM BINARY GATE: Mach renders a triangle natively AND in a browser
      tab (WebGPU). If this fails, pivot renderer to raylib + Emscripten
      before anything game-facing is written.

## Phase 1 — Renderer core (8–15 sessions)

- Window, input, camera; Mach triangle -> glTF mesh loading
- Minimal ECS (entity store, transforms)
- **Static geometry batching**: level meshes merged per material at
  import; acceptance: a ~500-object test level imports to <20 draw calls
- Light budget defaults (one shadow-caster) + `(render/stats)` cfuns
- wasm target keeps working through every milestone

## Phase 2 — Physics (6–10 sessions)

- Jolt init (single-threaded), body create/destroy, entity<->body sync
- Raycast, character controller
- Determinism notes documented (fixed timestep)

## Phase 3 — Navigation (5–8 sessions)

- Navmesh bake from level meshes, Detour path query
- `nav/find-path` in protocol, agent follows path sample

## Phase 4 — Janet layer (6–10 sessions)

- Janet environment boot, cfun bridge, error propagation
- NetREPL server in-process (TCP native, WebSocket web)
- Script hot-reload; environment survives reload
- Human day: write/tune the protocol doc before this phase starts

## Phase 5 — Crocotile integration (4–8 sessions)

Levels are built in Crocotile 3D; Fabula imports its output.

- glTF/GLB path (preferred for geometry): already loads in Phase 1;
  map Crocotile custom properties (glTF node extras) to Janet-visible
  component data
- Scene-data JSON path: parse .ctrn / "Export Scene Data" JSON for
  objects, instances, lights, cameras, custom global properties
- `(level/load-croctile path)` and `(level/load-gltf path)` in protocol
- Marker convention: object names / custom properties attach behavior
  via a mapping table in game scripts
- Collider generation from tile geometry (boxes or convex hulls per
  instance)

An in-house Crocotile-style editor is NOT part of this roadmap. It can be
added later if the Crocotile round-trip ever proves limiting; the engine
protocol it needs (selection, gizmos, undo) is the same one the game uses.

## Phase 6 — Hardening (8–12 sessions)

- Level authoring round-trip polish: import, fix, re-import from
  Crocotile stays fast (asset caching, glTF extras -> components)
- Prefabs (Crocotile .c3dp object exports as reusable entities)
- Hot path: edit level in Crocotile -> reload -> see changes via netrepl
  without restarting the game
- Packaging; wasm binary budget check; docs update

## Later / optional

- SharedArrayBuffer threading on web (currently deferred)
- In-house Crocotile-style editor if the round-trip workflow ever
  proves limiting (Janet-scripted editor behaviors: auto-tile rules,
  randomizers)
- Jolt version bumps as own sessions, gated by ABI drift tests

Calibration: ~2–2.5 calendar months from empty repo to "author a level in
Crocotile, import it, and script it live," assuming daily human review —
the in-house editor is gone from the critical path.
