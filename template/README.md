# My Fabula Game

Use Zig 0.16. Newer versions such as 0.17 do not work. Start writing your
game in `scripts/main.janet`. The Fabula version is pinned in
`build.zig.zon`.

## Native

```sh
zig build run
```

The game reloads scripts on save. Connect a Janet REPL client to
`127.0.0.1:9365` to evaluate code while the game runs.

## Web

Run these commands with Zig 0.16 on your `PATH`. `zig build
install-tools` downloads the pinned Zig and Emscripten for the wasm
builder into `~/.cache/fabula/tools`. Your `PATH` Zig still runs the
build, and `zig build wasm` uses the cached compiler and emsdk to build
the bundle.

```sh
zig build install-tools
zig build wasm
npx http-server zig-out/web
```

Open `my-game.html` from the local server. Physics and navigation are
enabled by default. Remove unused features from `--features` in
`build.zig` to reduce the bundle size.

## Assets

Put game files in `assets/` and load them with a path from the game
root:

```janet
(fbl.render/gen-mesh! {:kind :cube :size [1 1 1]
                       :texture "assets/cube.png"})
```

Native builds read the folder from disk. `zig build wasm` preloads it
into the web bundle, so the same path works on both targets. Rebuild
the bundle after changing an asset. glTF models load the same way with
`fbl.render/load-gltf`.

The starter cube uses the CC0 texture `assets/cube.png`.

## Release

Use `-Dnetrepl=false` to disable hot reload and the native REPL.

```sh
zig build -Doptimize=ReleaseSafe -Dnetrepl=false
zig build -Dnetrepl=false wasm
```

Web builds default to `ReleaseSafe`. Use
`zig build -Doptimize=ReleaseSmall -Dnetrepl=false wasm` for a smaller bundle.
