# Fabula — Architecture

Fabula is a 3D game engine written in Zig with a Janet scripting layer.
The engine is built by an AI agent in small supervised sessions; the human
writes games on top of it and lives in the Janet REPL.

## Stack

| Layer | Choice | Notes |
|---|---|---|
| Language | Zig 0.16.0 | pinned; see `tools/install.sh` |
| Renderer | raylib 6.2 | OpenGL 3.3 native, WebGL2 web via Emscripten 7; see "Renderer decision" |
| Physics | Jolt 5.3.1 via vendored `zjolt` (zig-gamedev/zphysics + JoltPhysicsC) | single-threaded config; SharedArrayBuffer policy deferred |
| Pathfinding | Recast/Detour via vendored `zrecast` v0.1.1 | upstream is stable, low drift risk |
| Scripting | Janet (amalgamated build, vendored) | netrepl server inside the engine |

## Principles

1. **Vendored, pinned, owned.** All third-party C/C++/Zig code is vendored
   and committed. Dependency upgrades never ride along with features;
   each upgrade is its own session gated by tests.
2. **WASM is a first-class target, not optional.** Every session ends with
   native build, wasm build, and tests passing. WASM is not retrofitted.
3. **The repository is the memory.** Decisions live in `docs/`, not in
   agent context. Sessions are short and start from these docs.
4. **One protocol.** All observable engine state is reachable from Janet
   through the cfuns in `docs/protocol.md`. There is no second access path.
   Level/asset tooling walks the same protocol the game scripts do.
5. **Levels are glTF/GLB scenes with custom properties.** Fabula is a
   consumer, not an authoring tool: levels are authored in Blender (or
   any glTF exporter carrying node extras) and imported as GLB; custom
   properties cross as glTF node extras and map to entities. No
   tool-specific scene-data JSON is parsed. An in-house editor is a
   possible later phase, not a roadmap deliverable.
6. **No filesystem assumptions.** Assets load through an asset-manager
   abstraction from day one so the wasm virtual-FS build stays trivial.

## Renderer decision (Phase 0 gate, closed)

The first renderer spike rendered a triangle natively, but it had no
compile path for web, and wasm is a first-class target — so the
pre-authorized pivot fired: the renderer is **raylib 6.2 + Emscripten**
(OpenGL 3.3 native; WebGL2 in the browser). Both gates passed: a native
triangle (raylib/GLFW/X11) and the same app running in a browser tab
(raylib PLATFORM_WEB, asm.js-free wasm). Spike details are recorded in
docs/journal.md. Game code must stay behind the engine's renderer seam
so a future renderer swap stays contained.

## Platforms

- Web: the primary, everywhere target. wasm32 (zig objects + emsdk
  link, `scripts/wasm-build` for games). Single-threaded Jolt. Assets
  bundled via Emscripten file system. COOP/COEP only if
  SharedArrayBuffer/threads ever adopted. Web renderer is WebGL2
  (Emscripten), no WebGPU dependency.
- Native (dev loop): builds and runs on Linux today. The roadmap
  carries the platform guarantees: mac next, then windows (see
  roadmap.md Later). The pinned toolchain bootstrap grows a platform
  branch when the first of those lands.
- Web frame path and bundle contracts are not per-example knowledge:
  the harness (src/host.zig) owns the rAF main loop, and `scripts/wasm`
  enforces the bundle contracts (asyncify, jolt/recast-free script-only
  bundles, binary budget) via `scripts/web-guard` at the end of every
  build. New game bundles are no-asyncify by default (the frame path
  must not cross a JS boundary); opting into ASYNCIFY is an edit to the
  contract list in scripts/web-guard, not a build flag flip.

## Distribution (landed, Phase 6)

Fabula ships as a lib + boilerplate template for downstream game repos.
Landed shape:

- **Engine lib**: the repo is the `build.zig.zon` dependency. Its build
  publishes the engine and host modules under fixed names
  (`b.addModule("engine")` / `b.addModule("host")`), so a game's
  `build.zig` reaches them with
  `b.dependency("fabula", ...).module("host")` and links the vendored
  deps (janet, jolt, recast, raylib) through the module graph. The fbl
  editor stubs travel with the lib (`scripts/lib/`). A game's native
  dev resolves them at runtime through `FABULA_DIR`, then the
  install-tools cache, and the wasm bundle preloads them itself.
  Feature switches (`phys`, `nav`, `netrepl`) bind inside the
  dependency's build. The netrepl release switch (`-Dnetrepl=false`)
  forwards through it.
- **Game boilerplate**: `template/` in the engine repo, the thin main
  (one `host.run` + the `__main_argc_argv` wasm shim) and
  `scripts/main.janet` with a starter scene. The repo tree carries
  game content only. The wasm build and the bundle contracts belong
  to the engine: the template's `build.zig` exposes a `zig build wasm`
  step that runs the engine's `scripts/wasm-build` through the
  dependency path (`dep.path("scripts/wasm-build")`, with `--name` from
  the game's exe and `--features` opt-in). `scripts/wasm-build` runs
  from the game repo root. It builds the bundle with the pinned tools
  (`FABULA_DIR`), the bootstrapped shared cache (`zig build
  install-tools` into `~/.cache/fabula/tools`, which mirrors the fbl
  stubs for native dev), or the system `zig`/`emcc` (warned fallback,
  because the pinned toolchain is not packaged: vendors travel, tools
  do not). It ends with the web-guard contract checks. Game repos
  carry no wasm tooling and updates ride the dependency.
- **Downstream CI**: `zig build` (native) plus `zig build wasm`
  (bundle + contracts) from the boilerplate, nothing else.
- **Game releases**: the netrepl server and the native hot-reload
  watcher are one feature switch. The template forwards
  `-Dnetrepl=false` into the engine dependency (native builds compile
  zero server code) and the wasm release drops the script poller from
  the shell (the wasm netrepl was never in the bundle).
- Still deferred: a CI workflow file for downstream repos and asset
  packaging beyond the `assets/` auto-preload.

The template is verified by a real downstream checkout: a copy with the
path dependency turned into `../fabula` runs the native build green
and boots its starter scene, and `zig build wasm` produces the bundle
under the contracts.

## Binary budget (CI-enforced)

Wasm release build stays under an agreed ceiling (start at ~20 MB).
Regressions fail CI. Bloat risk is engine code plus vendored C (Janet,
JoltC, Recast); raylib contributes a known, trimmable core. Tracked here.

## Rendering performance policy (adopted from feles-tales post-mortem)

feles-tales lost framerate to draw call explosion, shadow-casting point
lights, and PBR under many lights — measured fingerprints: pixel ratio
halved (`pixel-ratio * 0.5`) and 192px shadow maps. Fabula hard-codes the
lessons so Phase 1 builds them in:

- **Static geometry batching.** Level imports (Blender GLB and other
  glTF exporters) merge meshes into one per material/atlas before
  upload. Target: a level is
  a handful of draw calls for statics, not hundreds.
- **Light budget.** One shadow-casting directional light by default.
  Ambient/hemisphere cheap and free. Point/spot cast no shadows unless
  a script explicitly flags them. The default budget warns when a scene
  uses more than four point and spot lights.
- **Instancing** for repeated objects (enemies, pickups, props).
- **Live stats.** `render/stats` returns fps, draw calls, triangles,
  GPU-visible mesh count — inspectable from the netrepl while tuning.

These rules are **floors, not ceilings**. Batching is an import-time data
transform with zero runtime cost; the light budget is a default with
per-light escape flags; instancing is opt-in. Nothing here caps renderer
performance. The opposite danger is hot-path abstraction: no per-frame
allocations in ECS/update loops, no wrapper layers around draw submission,
no table indirection where a direct struct access works. New performance
features are added only with a `render/stats` before/after measurement
logged in `docs/journal.md`.

## Game loop (fixed timestep)

Adopted from prior art (feles-tales):

- Fixed timestep with accumulator; when delta exceeds the step, run
  multiple steps per frame; skip stepping while the window is hidden.
- Per-frame order: scene update callbacks -> physics step -> input
  post-update (clear just-pressed flags).
- **Per-scene delta factor**: scenes can time-scale their own delta
  (slow-mo, pause) without touching other scenes or physics.
- Frame counter is exposed to scripts (for every-N-frames logic).
- Physics determinism: single-threaded Jolt (`num_threads = 0`; jobs run
  on the calling thread), fixed 1/60 step, accumulator capped at 5
  catch-up steps (excess delta is dropped, never simulated as one large
  step), steps skipped while the window is hidden. With the same input
  sequence and step order the simulation reproduces across platforms.
  Queries (raycasts) run between steps against the current world state,
  outside the update loop.

## Engine systems and startup

Engine modules (renderer, physics, nav, input, audio, netrepl) are
systems with declared dependencies: each declares what must start before
it. Startup validates the graph (missing and cyclic depends rejected
before anything boots) and resolves it. Validation logic is pure and
tested. On web, some systems start async; the graph handles that.

## Entity lifecycle and teardown

Every entity is spawned with an **origin** (e.g. `:level-1`, `:player`,
`:editor`). Bulk cleanup is `ent/remove-by-origin` — this is what makes
level changes safe: loading a new level removes everything from the old
one. Destroying renderable entities also frees GPU resources (meshes,
materials) explicitly, never relying on the GC.

- Janet is compiled into the binary (amalgamated `janet.c`).
- The engine boots a Janet environment with the protocol cfuns registered.
- Native dev builds start a TCP netrepl server. It supports the spork
  netrepl protocol and a line protocol (`= result` / `E error`).
  Web dev bundles use [script hot reload](scripting.md#hot-reload).
  Game releases compile with
  `-Dnetrepl=false` and ship zero server code (the Phase 6 game template
  defaults to that). Live evaluation against a running game is a core
  feature of the dev loop.
- `os/` and `net/` modules are stubbed or disabled on the wasm target.
- On wasm, Zig code is compiled to objects (`wasm32-freestanding` via the
  pinned zig) and linked by emcc; the web entry point is exported as
  `__main_argc_argv` (see `src/triangle/main.zig`, `scripts/wasm`).

## Inputs

Action-based, never raw keys in game code: scripts configure
`key->action`, `button->action`, `axis-index->action` maps and query
actions only (`pressed?`, `just-pressed?`). Gamepad is optional; the
config validator rejects half-configured gamepad mappings. Raw key/state
access exists for the editor and debugging only.

## Repository layout (planned)

```
fabula/
├── build.zig / build.zig.zon
├── src/            engine (Zig)
├── vendor/         janet.c, recastnavigation, zjolt shim, etc.
├── scripts/        Janet game scripts (the actual games)
├── assets/
└── docs/           this folder
```
