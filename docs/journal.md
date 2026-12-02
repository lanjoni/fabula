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
- Phase 0 session 2 (2026-12-02) — renderer spike + pivot + wasm gate.
  - Toolchain: mach nominated Zig 2026.4.10-mach (== 0.16.0-dev.3142) is now
    the project compiler (tools/zig-mach, pinned tarball sha). Mach main
    hard-requires it via mach_zig_version; stock 0.17.1 cannot build mach.
    Glibc pinned to 2.38 in build.zig: host crt1.o (GCC 16, .sframe
    relocations) breaks this linker otherwise.
  - Mach spike: vendored mach@4be8e50 (== upstream main tip as of the
    session) + 5 deps; native gate passed (Vulkan triangle, NVIDIA RTX 4080,
    X11; intermittent Mach-core startup segfault observed ~1/8 runs upstream
    too, not investigated). Wasm gate IMPOSSIBLE: sysgpu `.webgpu` backend
    is a @compileError stub in current upstream, core has no wasm32 path.
  - Pivot (pre-authorized in architecture.md/roadmap): renderer = raylib 6.2
    + Emscripten 7.0.1. Gates passed: native triangle (GLFW/X11, GL 3.3) and
    browser tab triangle (WebGL2 via SwiftShader in headless Chromium).
    Mach vendor tree deleted. Game code must stay behind the renderer seam
    so a future Mach/wgpu swap stays contained.
  - Vendored raylib (src only), Xcursor 1.2.3 header (real one — GLFW's
    XcursorImage gained a `delay` field; a guessed stub misreads pixels for
    NULL), and hexops/x11-headers (XInput2.h etc. the host lacks).
  - zjolt vendored (zig-gamedev/zphysics@1414dba, Jolt 5.3.1, JoltPhysicsC
    v0.0.6; two small patches for this Zig: std.Thread.Mutex removed ->
    local spinlock, refAllDeclsRecursive removed) and zrecast v0.1.1
    (unpatched). Root `zig build test` runs both suites: 174/174.
  - Wasm wiring: `scripts/wasm` = emcc builds raylib PLATFORM_WEB objects +
    zig build-obj (wasm32-freestanding) for engine code, emcc links. Web
    entry point must be exported as `__main_argc_argv` (callMain convention)
    and raylib's synchronous web loop needs -sASYNCIFY (emscripten_sleep in
    WindowShouldClose). Verified in headless Chromium (screenshot: red
    triangle on sky-blue). scripts/check now = tests + ReleaseSafe native +
    wasm build.
  - Open for Phase 1+ (noted, not blockers): janet.c wasm build (engine boot
    on web), netrepl WebSocket bridge on web, raylib_h.zig regen procedure
    (translate-c, committed like janet_h.zig).
- Post-Phase 0 housekeeping (2026-12-02): gate apps moved to `examples/`
  (Mach-style layout; Phase 1 adds mesh/stats demos there). Canonical raylib
  bindings are `src/raylib_h.zig` (translate-c of the pinned raylib.h,
  regenerating like janet_h.zig when raylib is upgraded). Toolchain dir
  renamed tools/zig-mach -> tools/zig so the language name does not inherit
  the dropped engine; the version's "mach" comes from ziglang's nominated
  nightlies scheme, not from any dependency.
- Crocotile test fixture added (2026-12-02): the human installed Crocotile 3D
  2.7.5 and exported the waterfall-guide example scene.
  assets/test/croctile/waterfallGuide18.{crocotile,gltf}. glTF recon (glTF
  2.0 via THREE.GLTFExporter): 33 nodes / 33 meshes / 1 material / 1 atlas
  PNG embedded, ~0.2 MB total; custom properties survive as node extras (32
  of 33 nodes); objects export as separate named nodes (Tree
  Trunk/Branch/Top hierarchy, 16x "Tree Branch" for instancing), base
  tilemesh under "default". Phase 1 glTF loading validates against this
  file; Phase 5 extras->components maps against it.
