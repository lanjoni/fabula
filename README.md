# Fabula

A 3D game engine in Zig with a Janet scripting layer and WASM as a
first-class target. Levels are glTF/GLB scenes with custom properties,
authored in Blender (or any glTF exporter carrying node extras) and
imported. Games are written in Janet and developed live against a
running engine.

## Setup

```sh
tools/install.sh   # pinned zig + emsdk into tools/ (first run after clone)
scripts/check      # verify: tests + native build + wasm builds, all green
```

## Run an example

Native (with netrepl and hot reload):

```sh
zig build run-robot-arena   # or any other run-<example> step, see examples/README.md
```

Web (bundles and serves into `zig-out/web`):

```sh
scripts/wasm-compile-examples
npx http-server zig-out/web   # open fabula-robot-arena.html
```

The examples live in [examples/](examples/), one folder per bundle.
The folder listing carries the full rundown of what each proves.

## Start a game

With Zig 0.16 on `PATH`, copy `template/` and run the starter. Zig
fetches the Fabula revision pinned in the template.

```sh
cp -r template ../my-game && cd ../my-game
zig build run
```

One Zig file (`src/main.zig`, a single `host.run` call), one Janet
tree (`scripts/`). The web build and the bundle contracts stay here
in the engine (see template/README.md).

## Live development

Connect an editor (e.g. nvim + conjure, or any spork netrepl client)
to a running native game at `127.0.0.1:9365` and evaluate forms
against it. Saving a script applies to the running game. Retuned vars
take effect the next frame. On web, saving a script under
`examples/<name>/scripts/` reloads the running wasm within a couple
of seconds. Broken edits never crash the game: it keeps running
until the file is fixed. Details in docs/scripting.md.

## Docs

- [scripting.md](docs/scripting.md): writing games, the fbl modules, scenes, live tuning, hot reload
- [protocol.md](docs/protocol.md): the Janet-facing engine API (`fbl.<ns>` cfuns)
- [architecture.md](docs/architecture.md): stack decisions, platform policy, packaging
- [roadmap.md](docs/roadmap.md): phase plan and gates
- [journal.md](docs/journal.md): the decision log (latest entries are the current truth)
