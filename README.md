# Fabula

A 3D game engine in Zig with a Janet scripting layer and WASM as a
first-class target.

The engine is built in short supervised agent sessions; the human writes
games on top of it and lives in the Janet netrepl. Levels are authored in
Crocotile 3D and imported — Fabula never authors levels.

## Stack

- Zig 0.16.0 (pinned, official tarball; see tools/install.sh)
- raylib 6.2 renderer (OpenGL 3.3 native, WebGL2 on web via Emscripten)
- Jolt physics (single-threaded), Recast/Detour navigation, via vendored shims
- Janet 1.43.1 embedded (amalgamated, vendored)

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

Toolchain binaries are not committed:

```sh
tools/install.sh   # pinned zig + emsdk (url + sha at the top of the script)
scripts/check      # verify: tests + native + wasm, all green
```

Always build with the pinned compiler (`tools/zig/zig`), not the system
zig.

## Building and running

```sh
scripts/check                # all gates: tests + ReleaseSafe native + wasm
tools/zig/zig build run      # boot the engine
tools/zig/zig build run-gltf-view   # native fixture viewer
scripts/wasm                 # wasm build into zig-out/web

npx http-server zig-out/web -g
# then open http://127.0.0.1:8000/fabula-gltf-view.html
```

Third-party code lives vendored and pinned under `vendor/`.

## NetREPL (dev builds; native)

Engine dev builds start a small netrepl server inside the running
game. It speaks the spork netrepl wire protocol, and any
spork-netrepl editor client connects to it with zero config:
both the server and spork's client default to `127.0.0.1:9365`.
Live session against a running game:

```sh
tools/zig/zig build run-input-demo &   # any host-run game exposes this

# client side, any spork netrepl client:
janet -e '(import spork/netrepl) (netrepl/client "127.0.0.1" 9365)'
# => eval (fbl.render/stats)
# => {:fps 60 :draw-calls 2 :triangles 28384 :meshes 2}
```

The same wire is what spork-based editor netrepl clients use, so
form evaluation, result display and error reporting work as with
any Janet REPL in the editor.

`print` output from an eval merges into its result, so `(doc
fbl.render/gen-mesh!)` and friends read fine in the client window.

Retuning note:
- From the REPL, `(set speed 8)`, `(def speed 8)` and
  `(var speed 8)` all retune a declared var in place (the netrepl
  rewrites def/var to set when the symbol is already a var; plain
  Janet clients would need `(set ...)`). Scripts declare tunables as
  `(var ...)`; grouped tunables in `@{...}` tables + `put` work as
  well.

- `FABULA_REPL_PORT=<n>` — rebinding port (default 9365, the spork
  netrepl default)
- `FABULA_REPL=0` — run without the server
- `zig build -Dnetrepl=false` — compile the server code out entirely
  (what shipped games do; the Phase 6 game template defaults to this)
- netcat works too (line protocol): one line of Janet in, one line out —
  `= <printed result>` or `E <error>`; the spork netrepl framing
  (length-prefixed frames) is auto-detected per connection

## Web bundles (dev)

The web dev loop is one node server next to a reload on save — the
bundle tree reaches the game sources through a `zig-out/web/examples`
link that `scripts/wasm` creates, so saves are picked up without any
build step:

```sh
scripts/wasm                                  # web bundles (+ source link)
npx http-server zig-out/web                   # or python3 -m http.server -d ...
# open http://127.0.0.1:8080/fabula-input-demo.html
# edit examples/input-demo/scripts/main.janet and save —
# the running wasm re-evaluates it (~1-2 s), no restart
```

- The bundle's shell polls the served game scripts every second; on
  change it mirrors the file into the bundle's virtual FS, where the
  same mtime watcher as native applies the reload (scene teardown,
  fresh `register!`, same environment). `fabula: hot reload source
  changed:<path>` on the console per save, `fabula: hot reload
  applied` per reload (see docs/scripting.md Hot reload).
- Broken edits keep the game running with the sticky
  `hot-reload failed: <message>` line on the window; fixing the file
  reloads cleanly.
- The server must follow the `examples` link (node http-server and
  python http.server do; a `404 Not Found` on `/examples/.../main.janet`
  means the bundle predates `scripts/wasm`'s link — rebuild). Serving
  the repo root instead also works (the link is simply bypassed).
- Native-only tooling stays out of way: no netrepl server, no proxy.
  Bundles opened without edit-ability just never see a change.
