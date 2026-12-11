# Examples

Each example has a `main.zig` entry point and, when it uses Janet, a
`scripts/` directory. After [setup](../README.md#setup), run an example
from the repository root with the pinned compiler.

```sh
tools/zig/zig build run-<example-name>
```

| Example | Run step | What it shows |
|---|---|---|
| triangle | `run-triangle` | A raylib triangle using OpenGL 3.3 on Linux and WebGL2 on the web |
| hello-main | `run-hello-main` | Starting Janet, calling the engine through `fbl.*`, and handling script errors |
| input-demo | `run-input-demo` | Action-based input with WASD to move and click to fire |
| gltf-view | `run-gltf-view` | Loading and framing a glTF scene with lighting and shadows |
| batch-view | `run-batch-view` | Static geometry batching reduces 528 objects to two draw calls per frame |
| shadowmap | `run-shadowmap` | Directional shadows with a moving light and an animated robot |
| shadow-boxes | `run-shadow-boxes` | A spotlight casts shadows in a room lit from Janet |
| physics-shapes | `run-physics-shapes` | Jolt physics with boxes, capsules, and spheres you can launch |
| nav-agents | `run-nav-agents` | Agents use a Recast navigation mesh to find paths around a wall |
| nav-physics | `run-nav-physics` | Agents navigate a level with static colliders and pushable crates |
| robot-arena | `run-robot-arena` | A Janet game with combat, knockback, scoring, and a debug overlay |
| feles-level | `run-feles-level` | A glTF level with colliders, navigation, lights, enemies, pickups, and an exit |

Run `scripts/wasm-compile-examples` to build the web examples into
`zig-out/web`. Serve that directory with `npx http-server zig-out/web`
and open `fabula-<example-name>.html`. The examples that use Janet
support script hot reload.

Look in each example's `scripts/main.janet` for its input settings.
