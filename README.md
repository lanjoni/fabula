# Fabula

A 3D game engine in Zig with live Janet scripting and first-class
support for WebAssembly and native builds. Levels are glTF scenes with
custom properties.

Before you spend time exploring Fabula, I want you to know that most of
this repository was generated with AI. I explain why in the
[disclaimer](#disclaimer).

## Setup

The tool installer targets x86-64 Linux. Install the system libraries
used by the [native CI build](.github/workflows/pr.yaml), then run
`tools/install.sh` to install the pinned Zig and Emscripten tools.
Run `scripts/check` to verify the tests and the native and web builds.

## Run an example

The native example includes a network REPL and hot reload.

```sh
tools/zig/zig build run-robot-arena
```

For the web, build and serve the examples locally. You’ll need `npx`
from Node.js to run the server shown here.

```sh
scripts/wasm-compile-examples
npx http-server zig-out/web
```

Open `fabula-robot-arena.html` from the local server. For more examples
and their run commands, see the [examples guide](examples/README.md).

The release workflow publishes the example index and guides to GitHub Pages
when a `v*` tag is pushed. See the [publishing instructions](docs/architecture.md#publishing).

## Start a game

With Zig 0.16 on `PATH`, copy `template/` and run the starter. Zig
fetches the Fabula revision pinned in the template.

```sh
cp -r template ../my-game && cd ../my-game
zig build run
```

The starter calls `host.run` from `src/main.zig` and keeps game code
in `scripts/`. Start editing `scripts/main.janet`. The
[template guide](template/README.md) covers web and release builds.

## Live development

Connect a Janet netrepl client, such as Conjure for Neovim, to a running
native game at `127.0.0.1:9365` to evaluate code and tune values live.
Saving a script reloads it in native and web development builds. A
script error during reload appears in the game window. See the
[hot reload guide](docs/scripting.md#hot-reload) for details.

## Docs

- Write games in Janet with the [scripting guide](docs/scripting.md).
- Look up engine functions in the [Janet API reference](docs/protocol.md).
- Learn how the engine is built and packaged in the [architecture guide](docs/architecture.md).

The [roadmap](docs/roadmap.md) and [journal](docs/journal.md) were
written for the AI agents working on Fabula. They track plans, decisions,
and checks from development sessions.

## Credits

### Assets

- **Feles Tales Level 1** by Rafael Delboni. CC0 1.0 under the
  [Feles Tales asset license](https://github.com/rafaeldelboni/feles-tales#license).
- **Robot model** by Quaternius. CC0 1.0, as listed in the
  [raylib asset license](https://github.com/raysan5/raylib/blob/master/examples/models/resources/models/gltf/LICENSE).
- **Waterfall scene** from the [Crocotile 3D tutorial](https://crocotile3d.com/guide/waterfall/waterfall.html).
  The redistribution terms for the tutorial asset are unconfirmed.

### Libraries

- Janet (MIT). The notice is in the [amalgamated source](vendor/janet/janet.c).
- raylib (zlib/libpng). See the [raylib license](vendor/raylib/LICENSE).
- Jolt Physics and its C and Zig bindings (MIT). See the
  [Jolt license](vendor/zjolt/libs/Jolt/LICENSE) and
  [bindings license](vendor/zjolt/LICENSE).
- Recast/Detour (zlib) and its Zig bindings (MIT). See the
  [Recast license](vendor/zrecast/libs/recastnavigation/License.txt) and
  [bindings license](vendor/zrecast/LICENSE).
- GLFW, the X11 headers, and other bundled components carry their own
  notices under [`vendor/`](vendor/).

### Fabula code

Fabula’s own code is released under [The Unlicense](LICENSE).

## Disclaimer

I have mixed feelings about how AI is changing software development.
I wanted to understand where I fit in that change, so I tried building
this repository with AI doing most of the work. If you prefer to avoid
projects made with AI, I understand. Thanks for reading this far.

I have concerns about AI’s use of energy and natural resources, where
training data comes from and whether creators gave permission, and how
much control over data and information sits with a few wealthy people
and companies.

That concern about control shaped my choice of model. I used
[GLM-5.3-Flash](https://huggingface.co/zai-org/GLM-5.3-Flash#introduction)
for most of the project. Its public weights let people run
it independently of the company that made it. I also chose it for its
lower API price and because it was designed to use less compute on long
prompts. I used nearly 2 billion tokens and paid about US$60 in API fees.

I’d wanted to make a game engine for years and never found the time or
felt ready to build it. I wanted to write games in code, build for the
web and native platforms from the start, and use the engine for my own
games. I’d like to try making those games without AI.
