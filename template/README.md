# My Fabula Game

A Fabula game: your Zig is one `host.run` call (`src/main.zig`) and the
game itself is Janet under `scripts/main.janet`.

## Install

The engine (`fabula`) and its toolchain:

```sh
git clone https://github.com/rafaeldelboni/fabula ../fabula
export FABULA_DIR=$PWD/../fabula
```

`FABULA_DIR` gives the build the engine's pinned zig + emsdk and
resolves the engine-owned fbl editor stubs at runtime. Prefer your own
zig 0.16 / emsdk 7.0.1 and a fetched dependency instead? Then:

```sh
zig fetch --save=fabula <git-url-of-fabula>   # pins the engine package
```

(the wasm build warns when it must fall back to your system toolchain)

## Build

```sh
zig build run                   # dev, native: netrepl :9365, hot reload
```

The engine evaluates `scripts/main.janet` at boot. Live edit scripts —
the running game re-evaluates on save; or eval through netrepl.

## Release

```sh
zig build -Doptimize=ReleaseSafe -Dnetrepl=false
```

Zero server code: no netrepl, no hot-reload watcher.

## Web

```sh
zig build wasm                        # dev bundle + bundle contracts
zig build -Dnetrepl=false wasm        # release: no hot-reload poller
```

Output: `zig-out/web/my-game.html`.
