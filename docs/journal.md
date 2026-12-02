# Fabula — Decision Journal

Append-only. Each session that changes a decision adds one line here.
Agents read this first; the latest entry is the current truth.

- 2026-xx-xx — Project named `fabula` (Latin: "story"). Engine = the
  instrument; games = stories told in Janet scripts.
- Decided stack: Zig + Mach (WebGPU) + Jolt via zjolt + Recast/Detour via
  zrecast + Janet amalgamated. Rationale: each upstream is industry-proven;
  Zig wrappers are thin shims to be vendored and owned, not trusted as
  dependencies.
- Decided C++ shims (Jolt, Recast) are vendored at pinned versions; ABI
  drift guarded by tests; upgrades are standalone sessions.
- Fennel rejected (Lua-bound, limited); jank watched but not depended on
  (alpha; beta expected ~Jan 2027). Janet chosen for embedding quality,
  netrepl live-repl workflow, and C FFI.
- WASM is a first-class target from Phase 0; renderer pivot gate (native +
  browser triangle) must pass before Phase 1.
- Threading: single-threaded Jolt everywhere for now; SharedArrayBuffer
  deferred.
- Editor strategy: Crocotile-style tile/brush placement is built in-house
  (~10–15k LOC); Quake-style brush/CSG editing is NOT built — if needed,
  consume TrenchBroom `.map` files instead.
- Workflow: short agent sessions, one milestone each; repo docs are the
  memory; gates = tests + native + wasm builds green; journal updated every
  session.
- Ownership split: agent writes the engine; human writes the game and
  maintains docs/protocol.md.
- Decided level authoring happens in Crocotile 3D (commercial tool the
  human already uses); Fabula only imports — glTF/GLB exports (preferred,
  custom properties survive as node extras) and/or scene-data JSON
  (.ctrn / Export Scene Data, plain JSON). No in-house editor in the
  roadmap; possible later phase. Cut ~10–15 sessions from original plan
  and ~1 month from calibration.
- Studied feles-tales (human's prior ClojureScript game: amalgam engine
  layer + app game layer, Three/Rapier/Recast). Adopted its proven
  patterns: entity origin tags for safe teardown, FSM with transitions
  deferred to end of frame, action-based input with validated config,
  per-scene delta factor, fixed-timestep accumulator loop, systems with
  dependency-ordered startup validated before boot, `!` suffix convention
  and dependency-injection for script testability. Captured in
  architecture.md, protocol.md (scene/, input/, ent origin) and the new
  docs/scripting.md.
- Diagnosed feles-tales perf issue (low fps): likely draw call explosion
  from unbatched Crocotile glTF levels + shadow-casting point lights +
  PBR material under many lights; evidence in code: pixel ratio halved
  and 192px shadow maps. Adopted as engine policy: static geometry
  batching per material at import, one shadow-caster light budget,
  instancing for repeated objects, live render stats via netrepl
  (architecture.md; render/ namespace in protocol.md).
- Phase 0 session 1: repo skeleton. Vendored Janet 1.43.1 amalgamation
  (vendor/janet/janet.c + janet.h, pinned with SHA256SUMS). Zig 0.17.1
  build wired via build.zig/build.zig.zon (pinned min_zig_version).
  Note: Zig 0.17 removed @cImport; Janet bindings are generated with
  `zig translate-c vendor/janet/janet.h` and committed as
  src/janet_h.zig — regenerate only when Janet is upgraded. Engine boot
  (janet_init, core env, dostring) lives in src/engine.zig; `zig build
  test` covers it, `zig build` produces ./zig-out/bin/fabula which
  boots and prints the Janet version. `scripts/check` runs tests +
  ReleaseSafe native build. Remaining Phase 0 gates: vendor Mach +
  zjolt + zrecast, wire emsdk/zig-cc wasm build, wasm triangle gate.
- Roadmap updated with per-phase status; Phase 0 in progress (Janet
  vendored, native build green; Mach/zjolt/zrecast + wasm gate open).
