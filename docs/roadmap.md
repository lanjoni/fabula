# Fabula — Roadmap

Method: short supervised agent sessions. One milestone per session. A session
ends with native build + wasm build + tests green, and `journal.md` updated.
Failed sessions are reverted, not debugged forward.

## Phase 0 — Skeleton (3 sessions) — COMPLETE

Status: complete (2026-12-02, sessions 1–2). Janet 1.43.1 vendored; raylib
6.2 vendored after the renderer pivot; zjolt (Jolt 5.3.1) + zrecast vendored and
tested (174/174); wasm build green (`scripts/wasm`); `scripts/check` runs
tests + ReleaseSafe native + wasm.

Acceptance gates:

- [x] `build.zig` compiles raylib (vendored), zjolt (vendored Jolt), zrecast
      (vendored Recast/Detour), Janet amalgamated — all pinned, all committed
      (spike: native compiled + native triangle passed; web gate
      impossible → pivot, see journal 2026-12-02)
- [x] emsdk + zig wasm target wired (`scripts/wasm`: zig objects + emcc link)
- [x] local script: `zig build test` + native build + wasm build
      (`scripts/check`)
- [x] WASM BINARY GATE (pivoted renderer): raylib renders a triangle
      natively (X11/OpenGL 3.3) AND in a browser tab (WebGL2, verified via
      headless Chromium screenshot)

## Phase 1 — Renderer core (8–15 sessions)

- [x] Window, orbit-camera (app-level), glTF mesh loading
  (2026-12-02, sessions 1–2; details in docs/journal.md)
- [x] Camera as engine system: engine-orbit camera (`src/camera.zig`)
      drives the glTF viewer; apps only feed pointer deltas and map the
      orbit position onto raylib's Camera (2026-12-02). No camera/ cfuns
      in the protocol yet — a default camera namespace waits for the
      human's protocol sign-off
- [x] Minimal ECS (entity store, transforms) — `src/ecs.zig`, tested;
      origin tags + bulk teardown match the protocol; no Janet cfuns yet
      (landed without a journal entry; verified by tests 2026-12-02)
- [x] Input as engine system: action-based config (`input/configure`,
      `pressed?`/`just-pressed?` from protocol), no raw keys in apps
      (2026-12-02; cfuns in `src/input_api.zig`, systems startup graph in
      `src/systems.zig`, demo in `examples/input-demo`; engine boot on
      wasm still pending, so the demo is native-only)
- [x] **Static geometry batching**: level meshes merged per material at
      import; acceptance: a ~500-object test level imports to <20 draw calls
      (2026-12-02; `src/render_batch.zig` + `examples/batch-view`: 528
      objects bake to 2 batches = 2 draw calls/frame, native + wasm)
- [x] Light budget defaults (one shadow-caster) + `(render/stats)` cfuns
      (2026-12-02; `src/lighting.zig` budget with warn-once, `render_stats`
      + `render_stats_api` cfun, `lit_shader.zig` shared; `FABULA_UNLIT=1`
      knob for the lit/unlit A/B; wasm verified in-browser by the human)
- [x] wasm target keeps working through every milestone — bundles rebuilt
      green at every session; final Phase 1 check: batch-view in a real
      browser at the rAF-capped 59 fps (2026-12-02)

Phase 1 status: complete (2026-12-02, sessions on this date). Open
leftovers recorded in docs/journal.md belong to later phases: engine
boot on wasm (no example boots Janet on web yet, Phase 2+/Janet layer)
and the cosmetic WebGL `vertexAttribPointer` noise in raylib's ES2 batch
path (raylib upgrade session).

### Shadow rendering — to happen in Phase 1

The light budget's shadow-caster slot grows an actual render pass
(supersedes "deferred" notes above). Agreed toggle structure so existing
scenes see zero behavior or frame-cost change until a scene opts in:

- Per-light `cast_shadows` flag (script-visible): budgeted directional
  defaults to off; point/spot stay no-shadow unless flagged (matches the
  floors-not-ceiling policy).
- Runtime knob `FABULA_SHADOWS=0` (web: baked at build time) skips the
  pass and sets `shadowEnabled = 0` in the shader — identical output and
  frame cost to today.
- Shader term uses the fixed-slot pattern (uniforms always present, no
  recompiles); unbound sampler or disabled flag evaluates to `lit`.
- The pass belongs to the render system (adapters may not need new calls
  if the engine drives the shadow pass when a caster is enabled).
- [x] De-risking spike first (option A): shadow-map over real glTF data
  with the lit shader's alpha-discard semantics — the one unproven
  wrinkle (transparent texels must discard in the shadow pass too, or
  the canopy self-shadows wrongly). Candidate host: examples/gltf-view.
  (2026-12-02; A/B in the host proved both halves: cutoff 0.0 — no
  discard — corrupts self-shadowing exactly across the canopies;
  cutoff 1.1 — all discarded — empties the map. Details in
  docs/journal.md.)
- [x] Engine adoption behind the toggle structure above (per-light
  `cast_shadows`, runtime knob, zero-cost off-path).
  (2026-12-02; `src/render_shadow.zig` + the fixed-slot shadow term in
  `src/lit_shader.zig`; FABULA_SHADOWS=0 verified pixel-identical to the
  pre-shadow build apart from the FPS label; web verified with the
  same raw-GLES3 depth texture and the Module.ENV bake.)

## Phase 2 — Physics (6–10 sessions)

- [x] Jolt init (single-threaded), body create/destroy, entity<->body
      sync (2026-12-03, first session; `src/physics.zig` seam with the
      two-layer rig, `spawnLinked`/`sync` against the ECS store, tested;
      host: `examples/physics-shapes`, the engine port of Jolt's official
      Hello World (floor + velocity drop) with the performance test's
      PyramidScene layout, raylib-primitive rendering; native gate and
      wasm bundle green — physics-on-wasm proven by a node probe:
      init/world/120 steps, box settles on the floor). wasm ABI findings
      (em_alloc 16-byte alignment, Jolt stack size, wasm32 mirror drift)
      in docs/journal.md
- [x] Raycast: `World.raycast(from, to)` -> body/pos/normal/fraction
      (narrow-phase query, COM-relative world-space surface normal);
      demo-verified with injected clicks (2026-12-03; `src/physics.zig`,
      host `examples/physics-shapes`)
- [x] Character controller (2026-12-03, session 3; `src/physics.zig`
      `Character`/`spawnCharacter` on Jolt's CharacterVirtual, wasm32
      mirror rework unblocked it; host `examples/physics-shapes` grew a
      playable capsule: WASD walk, Space jump, camera follow),
      walls/ramps probed: wall holds, 20 deg ramp climbs, 60 deg ramp
      refused (max_slope 50)
- [x] Determinism notes documented (fixed timestep; architecture.md
      Game loop section, 2026-12-03)

## Phase 3 — Navigation — COMPLETE (2026-12-03, both deliverables in
## two sessions; both agents-follow-path samples land here, the Janet
## protocol surface lands in Phase 4 with the rest of the cfuns)

User-shaped deliverables (2026-12-03): (1) a sample with agents moving
and avoiding obstacles; (2) the same combined with physics — static
geometry is baked as obstacles, dynamic bodies are not, so agents can
push them.

- [x] Navmesh bake from level meshes, Detour path query (2026-12-03,
      session 1; `src/nav.zig` seam: `Nav.bake` from an indexed
      triangle soup with agent dims (radius/2 cell size), buffer-based
      `findPath` (nearest-poly -> corridor -> straight path, `.partial`
      for unreachable goals) and `randomPoint`; tested — detour around a
      wall, partial-in-island, off-mesh -> null, random-on-mesh; host
      `examples/nav-agents`: one triangle soup feeds both bake and draw,
      six agents wander by random-goal -> corners; native gate, wasm
      bundle (245 KB, nav ffi minus tilecache/crowd/abi units) and
      headless Chromium pass)
      wasm bundle (245 KB, nav ffi minus tilecache/crowd/abi units) and
      headless Chromium pass)
- [x] Deliverable 2: physics + nav — static colliders baked as
      obstacles, dynamic pushable bodies excluded from the mesh
      (2026-12-03, session 2, same session as the milestone above per
      user instruction; host `examples/nav-physics`: the level soup is
      both the navmesh source and static Jolt bodies, dynamic crates
      are pushable bodies never baked, agents are CharacterVirtual
      characters driven along navmesh corners, chest-ray probe shoves
      crates via `physics.World.applyImpulse`-family velocity-set;
      FABULA_PROBE=1 pins a scripted lane: agent walked (-3,0)->(-9,0)
      THROUGH a crate at (-6,0) pushing it to x=-10.03; native gate,
      wasm bundle 1.72 MB (joltc + zrecast), headless Chromium pass)

## Phase 4 — Janet layer (6–10 sessions)

- Janet environment boot, cfun bridge, error propagation
- `(nav/find-path from to)` and `(nav/bake meshes)` cfuns — the engine
  seam (`src/nav.zig`) is done and both Phase 3 samples follow path
  corners; only the Janet surface is left (protocol.md: "array of
  waypoints or nil"; precedent: ent/ exist Zig-side without cfuns)
- NetREPL server in-process (TCP native, WebSocket web)
- Script hot-reload; environment survives reload
- Human day: write/tune the protocol doc before this phase starts

Session plan (boundaries flex; one milestone per session; the examples'
host boilerplate is the agenda — window/loop/camera/physics setup all
move behind the protocol, games become Janet scripts; tuning-day gap
evidence in git history + journal, 2026-12-03):

1. **Human protocol day — DONE (2026-12-03).** protocol.md signed
   off: camera/, light cfuns, phys/ body+character surface, nav/bake
   format, ent data-first spawn + data table, game/ update hook.
2. **Janet boot + cfun bridge.** Environment boots with protocol
   cfuns; error propagation (a script error never crashes the engine);
   `game/quit` + frame counter.
3. **Engine-owned loop + scene/.** Fixed timestep, hidden-window skip,
   per-frame order (scene update -> physics -> input end-of-frame);
   scene/register/switch/push/pop + delta factor. Proof: input-demo
   runs from Janet.
4. **ent/ + render spawn surface.** `(ent/new! origin props)` /
   destroy/remove-by-origin + data table, mesh/model load + attach
   (glTF path proven in gltf-view).
5. **phys/ + nav/ cfuns.** Full body params (motion/friction/
   restitution/damping, cylinder), character controller surface,
   raycast, find-path/bake/randomPoint. Proof: physics-shapes or
   nav-agents from Janet.
6. **camera/ + lighting.** Default orbit camera + script cameras;
   Rig add/remove + cast_shadows flag. Proof: nav-physics from Janet.
7. **NetREPL** (TCP native, in-process).
8. **Hot reload** — environment survives re-evaluation.
9. **Web boot** — Janet engine boot on wasm + netrepl WebSocket bridge
   (Phase 1/2 leftover). wasm gate green all along.
10. **Backstop** — only leftovers shed from earlier sessions: decide
    example-harness dedupe (FABULA_* env, shot args) after the ports
    show what survives; docs updates.

Extra proof targets (user, 2026-12-03; expected to surface gaps as
the ports do): (1) a combat example — player damaging entities, via
sensor/trigger overlap or raycast hit tests, health in `ent/data`,
knockback via apply-impulse; forces the sensor/trigger decision
(feles-tales precedent: sensor colliders + intersect-sensor queries).
(2) a score example — exposes the missing text/HUD surface (nothing
in the protocol renders text today). Both get a mini protocol-tuning
round when reached.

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
