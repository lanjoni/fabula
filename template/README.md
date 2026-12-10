# My Fabula Game

A Fabula game: your Zig is one `host.run` call (`src/main.zig`) and the
game itself is Janet under `scripts/main.janet`.

## Install

Prerequisite: zig 0.16 on `PATH`. Everything else comes from the
engine dependency:

```sh
zig build install-tools        # pinned zig + emsdk -> ~/.cache/fabula/tools
```

(or point `FABULA_DIR` at an engine checkout: that checkout
carries the pinned toolchain, and `scripts/install-tools` is the
same bootstrap by hand).
`install-tools` also mirrors the engine-owned code stubs into the
cache, so native dev resolves them without an engine checkout.

## Native

### Build

```sh
zig build run
```

The engine evaluates `scripts/main.janet` at boot. Dev build: netrepl
on :9365 (or eval through it) and hot reload. Edit a script and the
running game re-evaluates on save.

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

### Release

```sh
zig build -Dnetrepl=false wasm
```

No hot-reload poller. The wasm netrepl was never in the bundle.
