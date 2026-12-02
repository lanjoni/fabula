# Fabula — Janet Protocol

This is the contract between the engine and everything that scripts it:
game scripts, the editor, and the live REPL. The human maintains this
document. Engine code implements it; it does not extend it without sign-off.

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

Planned namespaces (to be filled in as phases land):

## ent/ — entities

- `(ent/spawn archetype origin)` -> id
- `(ent/destroy id)`
- `(ent/remove-by-origin origin)` — bulk cleanup for level teardown
- `(ent/set-pos id [x y z])`, `(ent/get-pos id)`
- `(ent/set-rot id [x y z w])`, `(ent/get-rot id)`
- `(ent/set-scale id [x y z])`

## scene/ — lifecycle

Scenes follow a Phaser-like lifecycle, managed from Janet:

- `(scene/register key {:depends [...] :preload fn :create fn
  :update fn :destroy fn})` — scenes may depend on other scenes
- `(scene/switch key)` / `(scene/push key)` / `(scene/pop)`
- `(scene/set-delta-factor key factor)` — time-scale one scene (slow-mo,
  pause) without affecting physics or other scenes
- Update runs only for scenes with an `:update` fn; `:destroy` is the
  only place that must clean scene-local state

## input/ — action-based

Game code queries actions, never raw keys:

- `(input/configure {:key->action ... :button->action ...
  :axis-index->action ...})` — gamepad keys optional, but both gamepad
  maps required together or neither; invalid config throws
- `(input/pressed? action)`, `(input/just-pressed? action)`
- `just-pressed?` flags clear at end of frame after update callbacks

Status: `:done` for the three cfuns above (native; wasm pending engine
boot on web). Arguments are tables or structs; actions are keywords.

## phys/ — physics (Jolt)

- `(phys/raycast from to)` -> hit table `{:body :pos :normal :dist}` or nil
- `(phys/body-add id shape mass)` ; shapes: `:box :sphere :capsule :mesh`
- `(phys/body-set-kinematic id bool)`
- `(phys/apply-impulse id [x y z])`

## nav/ — pathfinding (Recast/Detour)

- `(nav/find-path from to)` -> array of waypoints or nil
- `(nav/bake meshes)` — triggers navmesh rebuild from level geometry

## render/ — stats and tuning

- `(render/stats)` -> `{:fps n :draw-calls n :triangles n :meshes n}`
- `(render/set-pixel-ratio ratio)` — explicit, never auto-halved
- Shadow/light budget violations log warnings once, not per frame

## game/ — loop and lifecycle

- `(game/quit)`
- `(game/set-update fn)` — register per-frame script hook
- Script hot-reload: engine re-evaluates `scripts/` on file change or
  explicit call; environment must survive reload.

## level/ — Crocotile integration

Levels are authored in Crocotile 3D. Fabula imports its output; it does
not author levels. Engine guarantees: teardown removes by origin and frees GPU
resources.

- `(level/load-croctile path)` — parse .ctrn / scene-data JSON, spawn
  entities from objects and instances (returns level root id)
- `(level/load-gltf path)` — same via glTF/GLB export (custom properties
  from Crocotile arrive as glTF node extras)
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

Status: `input/` is implemented (see above); ent/ and scene/ exist
Zig-side without cfuns; everything else remains planned.
