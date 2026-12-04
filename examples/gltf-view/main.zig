// Phase 4 session 3: gltf-view as a pure Janet script over the shared
// host harness (docs/protocol.md thin-main). The whole Zig side is the
// harness call; the script loads the Crocotile fixture via
// fbl.render/load-gltf, spawns it through fbl.ent/new! with a :mesh
// handle, and the harness auto-draws + auto-frames it.
const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "fabula gltf-view",
        .scripts = "examples/gltf-view/scripts",
    }) catch
        @panic("gltf-view: run failed");
}

// Web entry point: emscripten's callMain invokes `__main_argc_argv`;
// native builds use `main` directly (examples/triangle convention).
fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    main();
    return 0;
}

comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
