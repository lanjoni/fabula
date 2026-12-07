// Phase 4 session 4: physics-shapes as a pure Janet script over the
// shared host harness (docs/protocol.md thin-main). The whole Zig side
// is the harness call; the Jolt Hello World pyramid, shape drops,
// arena, character controller and ball launcher live in scripts/main.janet
// over fbl.phys + fbl.draw.
const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "fabula physics-shapes (Janet port)",
        .scripts = "examples/physics-shapes/scripts",
        .camera_dist = 45,
        // Left-click fires; right-hold orbits the camera.
        .orbit_button = 1,
    }) catch
        @panic("physics-shapes: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    main();
    return 0;
}

comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
