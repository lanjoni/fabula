# Fabula — Scripting conventions

This guide covers the conventions used by Fabula's Janet examples.
Start a new game with the [template](../template/README.md) and write
its entry script in `scripts/main.janet`. Look up engine functions in
the [Janet API reference](protocol.md).

## Naming

- Side-effecting functions end in `!` (`fbl.ent/new!`, `fbl.scene/switch!`).
  Everything else is pure and returns values.
- Keep functions small and pure where possible: pure logic is unit-testable
  and REPL-tunable. Side effects live at the edges.
- Give every `def`/`defn` a name a reader can pronounce on first pass
  (`forward-x`, not `fx`; `planar-len`, not `cl`). If a helper does a
  describable job, it becomes its own named fn — a 4-phase frame reads
  `(move-player) (draw-arena) (draw-bodies) (draw-hud …)`.
- Docstring what deserves it: module-level fns and anything exported to
  other scripts carry a one-line `(defn f "what it does" [args] …)`. The
  editor shows them on hover and the `fbl.` stubs already do this. Inside
  a small pure fn, well-named locals beat comments.

## Dependency injection

Pass dependencies such as entity stores as arguments or in a
`components` map. This lets you call the function with test data from
the REPL or a unit test.

## FSM pattern

Use a small finite-state machine (FSM) for entities with state, such as
the player or enemies.

- Each state declares `:enter-fn`, `:process-fn`, `:exit-fn`.
- `next!` only records the pending state; the actual transition happens
  **at the end of the frame**, after `:process-fn`. Never transition
  mid-frame — it causes order-dependent bugs.
- Keep FSM state in the entity data map, previous state included (useful
  for enter logic).

## Levels as data + markers

- A level script holds its asset path, scene key, and load call. Import
  geometry from glTF scenes with custom properties. Use the marker
  mapping table to give those nodes behavior in your game.
- Spawn everything from a level with one origin tag (e.g. `:level-2`);
  call `fbl.ent/remove-by-origin!` in the scene's destroy callback.
  The engine releases physics bodies and render assets with their
  entities. Remove script-owned lights and clear the navmesh there.
- Read only active glTF nodes for the level. Use world transforms for
  spawn markers and pass each node's mesh reference to render, physics,
  or navigation as needed. See the [Feles Tales level loader](../examples/feles-level/scripts/level.janet).

## Scenes

- Game, HUD, menus, debug views are scenes. A scene holds localized state
  in its own table and cleans it in `:destroy` — nothing leaks across
  scene switches.
- Use `fbl.scene/set-delta-factor!` for slow motion or pause in a scene.

## Input

Query actions only. Key/gamepad mappings are data in one place. If you
find raw key codes in gameplay code, move them to the input config.

## Live tuning (netrepl)

Native development builds start a network REPL at `127.0.0.1:9365`.
Use a spork-compatible Janet client or connect with netcat for the
line protocol. Set `FABULA_REPL_PORT` to change the port. Use
`FABULA_REPL=0` to disable the REPL at runtime or build with
`-Dnetrepl=false` to leave it out of a release.

- Declare tunables as `(var speed 10)` in the script and retune with
  `(set speed 8)` — `set` mutates the cell already-compiled code reads.
- `(def speed 8)` and `(var speed 8)` from the REPL on an
  already-var-bound symbol also retune: the netrepl rewrites them to
  `(set sym v)` (a raw def would fork a new binding the game cannot
  see — that is plain Janet, and the rule for any other client).
  Defs of new symbols and `defn` redefs keep normal behavior.
- Grouped tunables often read better as one mutable table:
  `(def cfg @{:speed 10 :range 20})`, read `(:speed cfg)`, retune with
  `(put cfg :speed 8)`. Tables mutate in place.

## Testing

- Use the Janet test runner via `jpm` for pure functions. Exercise
  engine calls and game scripts from the REPL while the game runs.
- Pass dependencies as arguments so tests can supply their own data.

## Modules — organizing game scripts

Game scripts import the fbl namespaces for the editor even though the
engine binds them at boot (`(import fbl/input :as fbl.input)` resolves
to scripts/lib/fbl/input.janet with the generated docstrings; the
module cache makes it free at runtime).

`scripts/main.janet` is the only file the engine evaluates by default;
it imports everything else. Imported scripts are plain Janet modules
(the game's script root is `host.run(.{ .scripts = ... })` data, not a
magic path — modules resolve under that root and main defaults to
`<scripts>/main.janet`):

- `(import ai/goblin)` loads `<scripts>/ai/goblin.janet` — the module
  path template `<scripts>/:all:.janet` is installed from the host's
  `.scripts` root (relative to the process cwd).
- One scripts root per game: keep every `import` under it. Modules
  resolving outside the root run fine but sit outside the reload
  boundary (not file-watched, not dropped by a reload) — that class
  is for engine-owned and vendor-installed scripts, not for sharing
  game code across projects. Don't reach outside with `../` paths.
- A module evaluates once per run — later imports hit the cache. A
  module-level `(var state @())` is a singleton shared game-wide; its
  top-level defs are its surface, reached as `goblin/update!`.
- One module evaluates once; keep side effects (engine calls) out of
  module load except for the main's scene registration, or the reload
  story gets murky.

## Hot reload

The engine re-evaluates game scripts in the running game. See the
[game API](protocol.md#fblgame--loop-and-lifecycle).

- `(fbl.game/reload!)` schedules a reload, applied at the start of
  the next frame. Dev builds also reload automatically (every
  ~0.5 s) when a script file changes — native via the mtime watch,
  web via the shell's script poller (below) — and the watcher covers
  main and every module imported under the scripts root at boot or
  after the last reload.
- A reload drops the game script modules from Janet's module cache
  (the `fbl/<ns>` stubs and system modules stay cached), tears the
  scene graph down (active scenes run `:destroy`, entities clean up
  through the origin/destroy conventions), then re-evaluates main in
  the same environment. The fresh `register!`/`switch!` calls bind
  the new closures, so edited behavior is live immediately.
- The environment survives: top-level defs from other sources, dyn
  bindings (netrepl `(setdyn ...)` values) and engine states (netrepl
  server, asset store, live-tuned fbl cfuns) all stay.
- Script-module state resets: main re-creating `(var speed 8)`
  replaces the binding, so netrepl-tuned var values are lost — reload
  re-evaluation is a restart of the data main owns. Engine states
  (entities, physics bodies, mesh handles) survive unless the script's
  own `:destroy` cleans them.
- Keep side effects out of module load (nothing re-runs module bodies
  except after a cache drop; make each behavior a named defn instead).
- A broken edit fails the reload with the error logged and a sticky
  red `hot-reload failed: <message>` line on the window (the harness
  draws it until the next successful reload clears it). The window
  keeps running. Fixing the file reloads the scenes.
- The watcher is dev-bundle tooling: game-release native builds
  (`-Dnetrepl=false`) carry neither the netrepl server nor the
  watcher; web dev bundles carry the poller (below). The
  `(fbl.game/reload!)` cfun stays everywhere (a game can bind it to
  an in-game reload button); on web its re-evaluation reads the
  baked script FS unless the poller has refreshed it.

Workflow (native, netrepl client connected): save the file — the
watcher applies it within about half a second; over the wire call
`(fbl.game/reload!)` instead. Tune the reloaded behavior with
var/set or `(setdyn ...)` values from the client.

Workflow (web): run `npx http-server zig-out/web -g` and open
`/<bundle>.html`. The page polls the served script files every second
and mirrors saves into its virtual FS for the watcher to reload.
Rebuild the bundle after adding new script files so the poller can
include them.
The console logs `fabula: hot reload source changed: <path>` when
it sees a save and `fabula: hot reload applied` after a successful reload.
