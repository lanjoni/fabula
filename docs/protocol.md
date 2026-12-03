# Fabula — Janet Protocol

This is the contract between the engine and everything that scripts it:
game scripts, the editor, and the live REPL. The human maintains this
document. Engine code implements it; it does not extend it without
sign-off.

Design rules:

- Entities are opaque handles (Janet abstract type or integer id). Never
  expose raw Zig pointers to scripts.
- Entities carry an **origin** tag at spawn; bulk cleanup removes by
  origin (level change = one call).
- Transform/position data crosses as Janet tuples or arrays of numbers.
- Every mutating function is safe to call from the REPL while the game loop
  is running (deferred or immediate execution decided per-function and
  documented here).
- Error handling: cfun functions return Janet errors on invalid input.
  Scripts must not be able to crash the engine.
- Mutating functions end in `!` (docs/scripting.md naming rule).

Decisions recorded 2026-12-03 (protocol tuning day, first Phase 4
session; raw decisions and evidence in git history + journal, this
date):

- `camera/` is a namespace with several camera modes (orbit,
  first-person, follow) — not one fixed orbit camera.
- Entities follow the feles-tales model: scripts compose entity props
  in data; engine handles travel inside the props table; per-entity
  state lives in a mutable data table.
- Physics is created from property tables, builder style (same pattern
  as feles-tales' rapier.builder): one table per component kind.
- `game/` has one per-frame update hook; scene/ `:update` is the other
  path. No separate fixed-step script hook.

Planned namespaces (to be filled in as phases land):

## ent/ — entities

Entities are data-first: the caller passes a props table, the engine
keeps it and attaches handles. Game logic lives in scripts.

- `(ent/new! origin props)` -> id — `origin` is required (drives bulk
  teardown). `props` may carry `:mesh` (a mesh handle from
  `render/load-gltf` or runtime geometry), `:pos [x y z]`,
  `:rot [x y z w]`, `:scale [x y z]`, plus any script-private keys.
- `(ent/destroy! id)`
- `(ent/remove-by-origin! origin)` — bulk cleanup for level teardown
- `(ent/set-pos! id [x y z])`, `(ent/get-pos id)`
- `(ent/set-rot! id [x y z w])`, `(ent/get-rot id)`
- `(ent/set-scale! id [x y z])`
- `(ent/data id)` -> the per-entity mutable table (FSM state, timers,
  counters). Performance-first: the bag is a plain engine-side table,
  read once per frame, mutated in place — no copies, no indirection,
  no per-frame allocation. Event reaction (hooks on data change) is
  intentionally open for now; the FSM pattern
  (`next!` -> transition at end of frame, docs/scripting.md) covers
  state-driven behavior until something like watches is proven to be
  needed by real gameplay.

## scene/ — lifecycle

Scenes follow a Phaser-like lifecycle, managed from Janet:

- `(scene/register! key {:depends [...] :preload fn :create fn
  :update fn :destroy fn})` — scenes may depend on other scenes
- `(scene/switch! key)` / `(scene/push! key)` / `(scene/pop!)`
- `(scene/set-delta-factor! key factor)` — time-scale one scene
  (slow-mo, pause) without affecting physics or other scenes
- Update runs only for scenes with an `:update` fn; `:destroy` is the
  only place that must clean scene-local state

## input/ — action-based

Game code queries actions, never raw keys:

- `(input/configure! {:key->action ... :button->action ...
  :axis-index->action ...})` — gamepad keys optional, but both gamepad
  maps required together or neither; invalid config throws
- `(input/pressed? action)`, `(input/just-pressed? action)`
- `just-pressed?` flags clear at end of frame after update callbacks

## phys/ — physics (Jolt)

One props table per component kind, created with builder-style cfuns
(feles-tales `rapier.builder` pattern). Invalid props throw.

- `(phys/body-add! props)` -> id — props: `:shape` (one of
  `[:box hx hy hz]`, `[:sphere r]`, `[:capsule half-height r]`,
  `[:cylinder half-height r]`, `[:mesh verts tris]`), `:pos`,
  `:rot [x y z w]`, `:motion :dynamic` (default) | `:static` |
  `:kinematic`, `:mass`, `:friction`, `:restitution`,
  `:angular-damping`
  - `:mesh` is for static terrain/level bodies only (Jolt MeshShape,
    triangle soup); the engine will accept it from mesh handles or
    explicit verts/tris when the first mesh-terrain level needs it —
    not implemented in the seam yet. Dynamic mesh props go through a
    convex hull shape (to come with Phase 5 colliders).
- `(phys/body-remove! id)`
- `(phys/body-pos id)`, `(phys/body-rot id)`
- `(phys/set-pos! id [x y z])`
- `(phys/set-velocity! id [x y z])`, `(phys/apply-impulse! id [x y z])`
- `(phys/set-gravity! [x y z])`
- `(phys/raycast from to)` -> hit table `{:body :pos :normal :dist}`
  or nil; raycasts run between steps against current world state

Character controller (CharacterVirtual under the hood):

- `(phys/character-new! props)` -> id — props: `:pos`, `:half-height`,
  `:radius`, `:max-slope-deg`, `:mass`, `:max-strength`
- `(phys/character-update! id dt)` — once per fixed step
- `(phys/character-set-velocity! id [x y z])`
- `(phys/character-velocity id)`, `(phys/character-on-ground? id)`
- `(phys/character-remove! id)`
- Characters link their entity transform automatically (origin-tagged
  entities, same as today's spawnCharacter seam)

## nav/ — pathfinding (Recast/Detour)

- `(nav/bake! meshes opts)` — high-level: `meshes` is an array of mesh
  handles (level geometry from render/ or runtime meshes); the engine
  reduces them to the triangle soup for the bake. `opts`:
  `:radius` (agent radius; drives cell size). A rebake replaces the
  active navmesh.
- `(nav/find-path from to)` -> array of waypoints `[x y z]` or nil;
  unreachable goals return a partial path when one exists
- `(nav/random-point)` -> `[x y z]` on the navmesh or nil. Stays
  engine-side on purpose: the point must lie on the navmesh, so it
  cannot be a pure math fn in scripts.

## render/ — assets, lights, stats

- Asset loading:
  - `(render/load-gltf path)` -> gltf handle (glTF/GLB)
  - `(render/gltf-nodes handle)` -> array of node tables
    `{:name :extras :pos :rot :scale}` — names + custom properties as
    data, so game scripts can run the feles-tales adapter pattern
    (glb scene -> level entities). The full level/ mapping lands with
    Phase 5.
  - GPU resources are freed by origin teardown (architecture.md), not
    by an explicit free call.
- Lights (budget policy: one shadow-casting directional by default,
  ~4 point/spot max):
  - `(render/light-add! props)` -> id — props: `:kind
    :directional|:point|:spot`, `:pos`, `:color`, `:intensity`,
    `:cast-shadows` (default `false`), plus other per-light toggles as
    they land. Over-budget lights are rejected (throw); violations log
    once, not per frame.
  - `(render/light-remove! id)`, `(render/light-set! id props)`
- `(render/stats)` -> `{:fps n :draw-calls n :triangles n :meshes n}`
- `(render/set-pixel-ratio ratio)` — explicit, never auto-halved

## camera/ — cameras

Several engine-implemented modes; scripts pick one and drive it.

- `(camera/set-mode! mode props)` — `:orbit` (props: `:center`,
  `:distance`), `:follow` (props: `:target` entity id, `:offset`,
  `:lerp`), `:first-person` (props: `:pos`, `:yaw`, `:pitch`)
- `(camera/update! props)` — mode-specific knobs: orbit
  (`:center`, `:distance`), follow (`:target`, `:offset`, `:lerp`),
  first-person (`:pos`, `:yaw`, `:pitch`)
- `(camera/orbit-rotate! dx dy)`, `(camera/orbit-zoom! d)` — pointer
  wiring for scripted orbit driving
- `(camera/pos)` -> `[x y z]`, `(camera/target)` -> `[x y z]`

## game/ — loop and lifecycle

- `(game/quit)`
- `(game/set-update! fn)` — fn runs every frame with
  `{:frame n :delta dt}` (`dt` = raw frame delta; scene delta factors
  do not apply to this hook)
- `(game/frame)` -> current frame counter
- The engine owns the fixed-timestep loop (accumulator, catch-up cap,
  skip-while-hidden); scripts never step physics themselves
- Script hot-reload: engine re-evaluates `scripts/` on file change or
  explicit call; environment must survive reload.

## level/ — Crocotile integration

Levels are authored in Crocotile 3D. Fabula imports its output; it does
not author levels. Engine guarantees: teardown removes by origin and frees GPU
resources.

- `(level/load-croctile path)` — parse .ctrn / scene-data JSON, spawn
  entities from objects and instances (returns level root id)
- `(level/load-gltf path)` — same via glTF/GLB export (custom properties
  from Crocotile arrive as glTF node extras); implemented as a script
  adapter over `render/load-gltf` + `render/gltf-nodes` + `ent/new!`
- `(level/instance-info id)` — source object name, tile layer, custom
  properties (for scripts to attach behavior by marker)
- `(level/colliders-from-meshes)` — generate simple box/convex colliders
  from imported tile geometry

Marker convention: scripts attach behavior to Crocotile objects by name or
custom property (e.g. object named `spawn-player`, `light`, `nav-blocker`).
The mapping table lives in game scripts, not in the engine.

## editor/ — in-house editing (optional, later)

No deliverable in the current roadmap. If it ever happens: selection,
gizmos, grid/plane snap, tile stamping, undo/redo as cfuns here.

Status: `input/` is done (native; wasm pending engine boot on web).
The camera/, ent/-data, phys/ builder + character, nav/, render/
lights + assets, and game/ update-hook surfaces were decided in the
2026-12-03 protocol tuning day and land in Phase 4 sessions 2–6.
scene/ and ent/ exist Zig-side without cfuns. `level/` is planned for
Phase 5. Debug harness flags (`FABULA_*`) stay out of the protocol —
example-host concerns.
