# My Fabula Game

A Fabula game: your Zig is one `host.run` call (`src/main.zig`) and the
game itself is Janet under `scripts/main.janet`.

## Install

Prerequisite: Zig 0.16 on `PATH`. Zig fetches the Fabula revision
pinned in `build.zig.zon`. For local engine development, replace the
`fabula` dependency with a path to your engine checkout.

```sh
zig build install-tools        # pinned Zig and Emscripten for WASM builds
```

The default tool cache is `~/.cache/fabula/tools`. Set `FABULA_DIR` to
reuse the tools from a checkout of the same engine revision.

## Native

### Build

```sh
zig build run
```

The engine evaluates `scripts/main.janet` at boot. Dev build: netrepl
on :9365 (or eval through it) and hot reload. Edit a script and the
running game re-evaluates on save. The native executable reads the
engine's Janet stubs from the dependency used to build it.

### Release

```sh
zig build -Doptimize=ReleaseSafe -Dnetrepl=false
```

Zero server code: no netrepl, no hot-reload watcher.

## Wasm

### Build

```sh
zig build wasm
```

Output `zig-out/web/my-game.html` under the engine's bundle contracts
(no asyncify, script-only features, 20 MB budget). Dev bundle carries
the script hot-reload poller.

For physics and navigation on the web, add `"--features", "phys,nav"`
to the `wasm_cmd` arguments in `build.zig`.

### Release

```sh
zig build -Dnetrepl=false wasm
```

No hot-reload poller. The wasm netrepl was never in the bundle.
