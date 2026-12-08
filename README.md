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

## NetREPL (dev builds)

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

### Web bundles

The engine in a browser tab speaks the same wire protocol over ONE
WebSocket to a local dev bridge (`tools/repl-bridge.py`), which pipes
editor TCP clients to the page byte-transparently. The editor workflow
is unchanged: connect the editor to `127.0.0.1:9365` exactly like for
a native game — it lands inside the browser's engine.

```sh
scripts/wasm                        # web bundles (netrepl riding along)
python3 -m http.server 8000 -d zig-out/web   # serve (file:// blocks the fetch)
tools/repl-bridge.py                # TCP 9365 <-> the page's WebSocket

# open http://127.0.0.1:8000/fabula-physics-shapes.html, then connect
# any spork netrepl client (editor or `janet -e ...`) to 127.0.0.1:9365
```

Notes:
- The engine reconnects to the bridge with backoff while it is away
  (the page can start before the bridge), and resets its session per
  connection, so each editor client re-decides the dialect like on
  native. Attach happens within ~0.5 s of the bridge appearing; with
  the bridge away, connect attempts are bounded (~6 over ~18 s, then
  give up — see the troubleshooting note below; browsers log every
  refused attempt and that cannot be silenced from wasm).
- One editor client at a time (the page is one engine session). An
  editor that connects before the page queues its bytes.
- The bridge must run on the same machine as the browser (the engine
  dials `ws://127.0.0.1:9365`, the browser's own localhost; pass
  `--host`/`--port` to move it alongside `FABULA_REPL_PORT`).
- "Firefox can't establish a connection to the server at
  ws://127.0.0.1:9365/" in the browser console means the bridge was
  not listening at that moment (the engine logs its own
  `fabula: netrepl: no bridge at ...` line on the first failure). The
  engine retries ~6 times over the first ~18 s and then prints
  `giving up ... reload the page`; start the bridge within that window
  (or start it and reload). Every additional browser error line is one
  more refused attempt, not a new problem.
- The bridge is a dev tool (Python 3, stdlib only); verification
  without an editor: `scripts/web-repl` (bridge + headless Chromium +
  `tools/repl-probe.py` over the real wire).
- `FABULA_REPL=0` (web: bake it into `Module.ENV`) disables the
  connect-out; `-Dnetrepl=false` still compiles the server code out.
