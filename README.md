# Fabula

A 3D game engine in Zig with a Janet scripting layer and WASM as a
first-class target. Levels are glTF/GLB scenes with custom properties,
authored in Blender (or any glTF exporter carrying node extras) and
imported; games are written in Janet and developed live against a
running engine.

## Setup

```sh
tools/install.sh   # pinned zig + emsdk (first run after clone)
scripts/check      # verify: tests + native + wasm, all green
```

## Run a game

```sh
# native, with the live repl:
tools/zig/zig build run-input-demo   # or run-gltf-view, run-nav-physics, ...

# web, in the browser:
scripts/wasm                        # bundles into zig-out/web
npx http-server zig-out/web         # then open fabula-input-demo.html
```

The web canvas scales to fit the browser window at its original aspect
ratio and internal render resolution.

Add `?uncapped` to remove Fabula's 60 FPS cap in WASM. The game follows
the browser's animation frame schedule. To benchmark above display
refresh, use a separate browser profile. In Firefox, set
`layout.frame_rate` to `0` in `about:config`. In Chromium, launch with
`--disable-frame-rate-limit`.

Run Robot Arena with `tools/zig/zig build run-robot-arena` or open
`fabula-robot-arena.html` from the web server. Use WASD to move, Space to
jump, the mouse to aim, and left click to punch. Clear all six enemies
before the robot runs out of health. Press R to restart and B to toggle
the debug overlay.

Run the Feles Tales Level 1 example with `tools/zig/zig build run-feles-level`
or open `fabula-feles-level.html` from the web server. Move with WASD or
the arrow keys and hold Shift to run. Press B to show colliders, triggers,
and navigation paths. Press L to toggle the enemy spotlights and check
the FPS in the top-right corner. Use `FABULA_MAXFPS=0` to uncap the
native build for that comparison. Pick up a score before entering the
exit area. The example prints the level change when you enter.

## Live development

Connect an editor (nvim + conjure, or any spork netrepl client) to a
running native game at `127.0.0.1:9365` and evaluate forms against it.
Saving a script applies to the running game; retuned vars take effect
the next frame. Details in docs/scripting.md.

On web, edit a script under `examples/<name>/scripts/` and save — the
running wasm reloads it within a couple of seconds. Broken edits never
crash the game: it keeps running until the file is fixed.

## Docs

- `docs/scripting.md` — writing games: fbl modules, scenes, live tuning, hot reload
- `docs/protocol.md` — the Janet-facing engine API
- `docs/architecture.md` — stack decisions, platform policy
- `docs/roadmap.md` — phase plan and gates; `docs/journal.md` — decision log

Third-party code is vendored and pinned under `vendor/`.
