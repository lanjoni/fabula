# My Fabula Game — boilerplate template

The game-template shape from the engine's `docs/architecture.md`
"Distribution": the engine is a `build.zig.zon` dependency, your whole
Zig side is one `host.run` call, and the repo tree carries game content
only — `scripts/main.janet` and `src/main.zig`. The wasm build and the
bundle contracts are the engine's, reached through the dependency (no
wasm tooling ships in the game repo).

## Layout

```
build.zig           target fix + engine dep wiring + the wasm step
build.zig.zon       the fabula dependency (path default; see below)
scripts/main.janet  the engine evaluates this at boot
src/main.zig        thin main: one host.run + the wasm entry shim
```

## Building

Native (dev build: netrepl on 9365, hot reload watching `scripts/`):

    zig build            # the engine's pinned zig, or any zig 0.16
    zig build run

Game release (zero server code — the engine compiles out the netrepl
server and the native hot-reload watcher; the web poller is dropped
from the generated shell):

    zig build -Doptimize=ReleaseSafe -Dnetrepl=false
    zig build -Dnetrepl=false wasm

Web bundle (builds the game into `zig-out/web/my-game.html` and
enforces the engine's bundle contracts):

    zig build wasm

The wasm step runs the engine's `scripts/wasm-game` through the
dependency path; the pinned tools (zig, emsdk) resolve from
`FABULA_DIR` when set (the engine checkout, as the build.zig.zon path
default), or from the system `zig`/`emcc` on `PATH` (with a drift
warning — the bundle contracts are toolchain version-sensitive). A
game that uses physics or navigation adds
`--features phys,nav` to the wasm step args in `build.zig`.

Native dev resolves the engine-owned fbl editor stubs through
`FABULA_DIR` (the template main already does); the wasm bundle
preloads them itself.

## The engine dependency

`build.zig.zon` points at the engine repo that ships this template
(`.` resolves there from inside `template/`). For a real downstream
repo, fetch the engine once and let zig pin it — replace the `.path`
dependency with:

    zig fetch --save=fabula <git-url-of-fabula>

`build.zig` needs no change (the dependency path lookup works for
fetched deps too; wasm-game finds the vendors in the package cache,
and the pinned tools still come from `FABULA_DIR`).

Known template gaps (deferred, see the engine journal): a CI workflow
file, asset packaging details beyond the `assets/` auto-preload, and a
release story for stripping the netrepl from dependency builds (the
engine switches it off with `-Dnetrepl=false` in its own repo).
