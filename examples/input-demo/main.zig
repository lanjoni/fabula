// Phase 4 session 2: input-demo is a pure Janet script over the shared
// host harness — the whole Zig side is one host.run call (plus the
// emscripten entry shim). Scene behavior and visuals live in
// scripts/main.janet (fbl.scene + fbl.input + fbl.draw).
const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "fabula input demo",
        .scripts = "examples/input-demo/scripts",
        .camera_dist = 24,
    }) catch
        @panic("input-demo: boot failed");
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
