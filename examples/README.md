# Examples

One folder per example: `main.zig` is the Zig side (one `host.run`
call) and `scripts/` carries the Janet game. Run any of them natively
(dev build: netrepl :9365 and hot reload):

```sh
zig build run-<example-name>
```

| Example | Run step | What it proves |
|---|---|---|
| triangle | `zig build run-triangle` | The renderer gate: a raylib triangle (OpenGL 3.3 native, WebGL2 web) |
| hello-main | `zig build run-hello-main` | The harness gate: Janet boots, `fbl.*` bridge binds, script errors eval-fail cleanly |
| input-demo | `zig build run-input-demo` | Action-based input: WASD move, click to fire, WASD+click wired through `fbl.input` |
| gltf-view | `zig build run-gltf-view` | glTF loading: the fixture asset auto-framed under the lit shader and shadow rig |
| batch-view | `zig build run-batch-view` | Static geometry batching: 528 objects bake into 2 draw calls per frame |
| shadowmap | `zig build run-shadowmap` | Directional shadow maps with a script-owned moving light and a skinned robot |
| shadow-boxes | `zig build run-shadow-boxes` | A spot shadow caster over a dark room of boxes, script-lit via `fbl.render` |
| physics-shapes | `zig build run-physics-shapes` | Jolt physics: spawn boxes/capsules/spheres with bodies and impulses, click to launch |
| nav-agents | `zig build run-nav-agents` | Recast navmesh: agents find paths around a wall and wander to random goals |
| nav-physics | `zig build run-nav-physics` | Navmesh + physics together: agents push pushable crates, statics are baked colliders |
| robot-arena | `zig build run-robot-arena` | A complete Janet game: combat (raycast punches), knockback, score, HUD, debug overlay |
| feles-level | `zig build run-feles-level` | A full glTF level import: colliders, navmesh, lights, enemies, pickups and an exit |

The wasm bundles build with `scripts/wasm-compile-examples` into `zig-out/web` (serve
with `npx http-server zig-out/web`). Each example also runs there as
`fabula-<example-name>.html` with script hot reload (triangle is the
pre-Janet renderer gate: no engine, no scripts).

Each demo's input map sits at the top of its `scripts/main.janet`.
Tuning knobs are `FABULA_*` runtime env vars (see
docs/architecture.md), e.g. `FABULA_PROBE=1` pins nav-physics' scripted lane.
