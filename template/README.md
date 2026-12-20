# My Fabula Game

Use Zig 0.17.1. Start writing your game in `scripts/main.janet`. The
Fabula version is pinned in `build.zig.zon`.

## Native

Follow Fabula's [native setup](https://github.com/rafaeldelboni/fabula#setup).
To use macOS support from a local Fabula checkout before it is pinned here,
replace the `.url` and `.hash` under `.fabula` in `build.zig.zon` with
`.path = "../fabula"` (adjust the path to your checkout).

```sh
zig build run
```

The game reloads scripts on save. Connect a Janet REPL client to
`127.0.0.1:9365` to evaluate code while the game runs.

## Web

Run these commands with Zig 0.17.1 on your `PATH`. `zig build
install-tools` downloads the pinned Emscripten into
`~/.cache/fabula/tools`; `zig build wasm` uses your `PATH` Zig and the
cached emsdk to build the bundle.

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

## Save data

Use `fbl.storage` to save data. Native builds write files under `save/`
(or `FABULA_SAVE_DIR`). Web builds use browser storage. Marshal Janet
data to a string before saving:

```janet
(fbl.storage/write! "slot-1" (string (marshal {:score 12})))
```

## Release

Use `-Dnetrepl=false` to disable hot reload and the native REPL.

```sh
zig build -Doptimize=safe -Dnetrepl=false
zig build -Dnetrepl=false wasm
```

Web builds default to `safe`. Use
`zig build -Doptimize=small -Dnetrepl=false wasm` for a smaller bundle.
