# My Fabula Game

Use Zig 0.16. Start writing your game in `scripts/main.janet`.
The Fabula version is pinned in `build.zig.zon`.

## Native

```sh
zig build run
```

The game reloads scripts on save. Connect a Janet REPL client to
`127.0.0.1:9365` to evaluate code while the game runs.

## Web

```sh
zig build install-tools
zig build wasm
npx http-server zig-out/web
```

Open `my-game.html` from the local server. Physics and navigation are
enabled by default. Remove unused features from `--features` in
`build.zig` to reduce the bundle size.

## Release

Use `-Dnetrepl=false` to disable hot reload and the native REPL.

```sh
zig build -Doptimize=ReleaseSafe -Dnetrepl=false
zig build -Dnetrepl=false wasm
```

Web builds default to `ReleaseSafe`. Use
`zig build -Doptimize=ReleaseSmall -Dnetrepl=false wasm` for a smaller bundle.
