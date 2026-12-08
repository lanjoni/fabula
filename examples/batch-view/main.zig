// Phase 4 item 6: batch-view as a pure Janet script over the shared
// host harness (docs/protocol.md thin-main). The script loads the
// Crocotile fixture, lays the instance grid, bakes it via
// fbl.render/bake!, and draws the level + HUD; the whole Zig side is
// this harness call plus the batchview/lights game cfun (host cfg
// data: env values a Janet script cannot read).
const std = @import("std");
const host = @import("host");
const eng = @import("engine");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

// FABULA_LIGHTS=<0..4>: the old Zig demo's moving point-light count.
fn lightCount() i32 {
    const v = getenv("FABULA_LIGHTS") orelse return 0;
    const n = std.fmt.parseInt(i32, std.mem.span(v), 10) catch 0;
    return @intCast(@min(@max(n, 0), 4));
}

fn setup(e: *eng.Engine) anyerror!void {
    e.define(
        "batchview/lights",
        lightCount,
        "(batchview/lights)\n\nThe FABULA_LIGHTS env value (0-4, default 0): how many orbiting point lights the demo animates.",
    );
}

pub fn main() void {
    host.run(.{
        .title = "fabula batch-view",
        .scripts = "examples/batch-view/scripts",
        .setup = setup,
    }) catch
        @panic("batch-view: run failed");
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
