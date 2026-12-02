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

## Testing

- Pure functions get tests (Janet test runner via `jpm`); scripts and
  cfuns get exercised in the REPL against the running engine instead.
- Injected dependencies make fake components trivial — the feles-tales
  mock strategy (module aliases) has no Janet equivalent, so design
  functions to take data in rather than import engine modules.
