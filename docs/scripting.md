# Fabula — Scripting conventions

Patterns for Janet game scripts (`scripts/`). These are adapted from
feles-tales (ClojureScript/Three.js), where they held up over a full game:
the engine does not enforce them, but every Fabula example should follow
them.

## Naming

- Side-effecting functions end in `!` (`ent/spawn!`, `scene/switch!`).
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

## Dependency injection, not globals

Pass what a function needs (system handles, entity stores, audio ctx) as
arguments or a `components` map — never reach globals. This is what makes
scripts mockable and REPL-friendlier: you can call a behavior with fake
components.

## FSM pattern

Game entities with state (player, enemies, HUD flows) use a small FSM:

- Each state declares `:enter-fn`, `:process-fn`, `:exit-fn`.
- `next!` only records the pending state; the actual transition happens
  **at the end of the frame**, after `:process-fn`. Never transition
  mid-frame — it causes order-dependent bugs.
- Keep FSM state in the entity data map, previous state included (useful
  for enter logic).

A reference Janet implementation ships with the engine (`scripts/lib/fsm.janet`).

## Levels as data + markers

- A level file is thin: paths, level key, load call. Geometry comes from
  Crocotile (glTF/GLB); behavior comes from the marker mapping table.
- Spawn everything from a level with one origin tag (e.g. `:level-2`);
  teardown is `ent/remove-by-origin!` plus explicit disposal of GPU
  resources handled by the engine.

## Scenes

- Game, HUD, menus, debug views are scenes. A scene holds localized state
  in its own table and cleans it in `:destroy` — nothing leaks across
  scene switches.
- Time-scaling (slow-mo, pause) goes through `scene/set-delta-factor`,
  not through ad-hoc delta math in scripts.

## Input

Query actions only. Key/gamepad mappings are data in one place. If you
find raw key codes in gameplay code, move them to the input config.

## Live tuning (netrepl)

Values the game reads every frame can be retuned live from a
connected netrepl client (the server speaks the spork netrepl
protocol), with one Janet rule to respect:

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

- Pure functions get tests (Janet test runner via `jpm`); scripts and
  cfuns get exercised in the REPL against the running engine instead.
- Injected dependencies make fake components trivial — the feles-tales
  mock strategy (module aliases) has no Janet equivalent, so design
  functions to take data in rather than import engine modules.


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
- A module evaluates once per run — later imports hit the cache. A
  module-level `(var state @())` is a singleton shared game-wide; its
  top-level defs are its surface, reached as `goblin/update!`.
- One module evaluates once; keep side effects (engine calls) out of
  module load except for the main's scene registration, or the reload
  story gets murky.
- Hot-reload note: the engine re-evaluates evalFile-tracked scripts,
  but imported modules stay in the module cache. When games need live
  reload of imported modules, the reload path must drop the module
  cache too — that lands with the hot-reload session, not before.
