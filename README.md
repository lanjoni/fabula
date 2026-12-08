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

## NetREPL (native)

Engine builds start a small REPL server on `localhost:9360` (line
protocol, netcat-friendly). Eval a Janet form live against the running
game — the same `fbl.*` surface the scripts use:

```sh
tools/zig/zig build run-gltf-view &
# in another terminal:
python3 -c "import socket;s=socket.create_connection(('127.0.0.1',9360));\
s.sendall(b'(fbl.render/stats)\\n');print(s.recv(400))"
# => = {:fps 60 :draw-calls 2 :triangles 28384 :meshes 2}
```

Replies: `= <printed result>` or `E <error message>`, one line each.

- `FABULA_REPL_PORT=<n>` — rebinding port (default 9360)
- `FABULA_REPL=0` — run without the server
- `zig build -Dnetrepl=false` — compile the server code out entirely
  (what shipped games do; the Phase 6 game template defaults to this)
